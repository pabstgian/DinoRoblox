-- Secret-only film. The award comes from Reveal's existing card, never from a second draw.
-- One clock drives camera, pose, effects and sound. Only local effects are added to the plaza.
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage").Shared
local player = game:GetService("Players").LocalPlayer
local Map = require(Shared.Config.Map)
local Builder = require(Shared.Modules.DinoBuilder)
local EggModel = require(Shared.Modules.EggModel)
local Settings = require(script.Parent.Settings)
local Sky = require(script.Parent.SecretSky)
local Crater = require(script.Parent.SecretCrater)
local Film = {}

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, exp, clamp = math.sin, math.cos, math.exp, math.clamp
local up = Vector3.yAxis
local START, IMPACT, SPLIT, ROAR, END = -2, 4.45, 6.88, 9.46, 12.34
local ENTRY_HEIGHT = 1920
local APPROACH = V(-365,0,-275)

local function smooth(t,a,b)
	local x = clamp((t-a)/(b-a),0,1)
	return x*x*(3-2*x)
end

-- Start loading each voice on entry. A late cue cannot spill into the next result.
local function score(parent)
	local cues = {
		-- time, sound key, gain, playback speed, duration
		{START,"secretRise",.35,.51,2.26},
		{-.52,"super",.59,.64,1.38},
		{.12,"epicThunder",.45,1.13,2.24},
		{.56,"mythicRumble",.61,1.02,3.8},
		{1.94,"whoosh",.58,.73,1.25},
		{3.34,"specialWindup",.87,.78,1.1},
		{IMPACT,"mythicImpact",1,.85,1.45},
		{IMPACT,"eggImpact",.86,.76,1.56},
		{IMPACT+.18,"epicThunder",.39,.79,1.48},
		{5.66,"eggCrack",.91,.69,.48},
		{6.14,"eggCrack",.83,.94,.4},
		{6.31,"whoosh",.42,.86,.72},
		{SPLIT,"eggHatch",1,.74,1.15},
		{SPLIT,"eggImpact",.76,1.18,1.54},
		{7.04,"legendaryChoir",.52,.72,2.43},
		{8.86,"mythicRumble",.37,.72,2.7},
		{ROAR-.08,"legendaryRoar",1.32,.94,2.95},
		{ROAR,"eggImpact",.62,.92,1.42},
		{ROAR+.16,"legendaryRoar",.49,.69,2.58},
		{10.62,"secretRise",.43,1.12,1.72},
	}
	local group = SoundService:FindFirstChild("GameSfxGroup")
	local output = Instance.new("AudioDeviceOutput")
	output.Parent=parent
	for _,cue in cues do
		local id = Settings.sounds[cue[2]]
		if id and id~="" then
			local p = Instance.new("AudioPlayer")
			p.Name,p.Asset,p.PlaybackSpeed,p.Volume = cue[2],id,cue[4],0
			p.Parent = parent
			local wire = Instance.new("Wire")
			wire.SourceInstance,wire.TargetInstance,wire.Parent = p,output,p
			cue[6]=p
		end
	end
	return function(t)
		local volume = Settings.soundVolume*(if group then group.Volume else 1)
		for _,cue in cues do
			local player,age = cue[6],t-cue[1]
			if player and age>=0 then
				if age>=cue[5] then
					player:Stop()
					cue[6]=nil
				else
					if not cue[7] and player.IsReady then
						player.TimePosition = age*cue[4]
						player:Play()
						cue[7]=true
					end
					player.Volume=volume*cue[3]*(1-smooth(age,cue[5]*.69,cue[5]))
				end
			end
		end
	end
end

local function hero(ctx,baseCF)
	local id = ctx.card.dinoId
	local model = Builder.build(id,{detail="full",animated=true,variant=if ctx.view.variantHidden then "None" else ctx.card.variant or "None",scale=1,castShadow=true})
	model:RemoveTag(Builder.Settings.tag)
	local marine = model:GetAttribute("BodyPlan")=="MarineReptile"
	local tall = model:GetAttribute("BodyPlan")=="Sauropod"
	local _,size = model:GetBoundingBox()
	local factor = math.min(8/size.Y,(if marine then 17 else 15)/size.Z)
	model:ScaleTo(model:GetScale()*factor)
	local fullScale=model:GetScale()
	local box,scaled = model:GetBoundingBox()
	local height = scaled.Y
	local base = height*.5-box.Position.Y
	local motors = Builder.getJoints(model)
	-- The sculpted mouths are already open in the bind pose. Close them for the inhale.
	local restJaw = if tall then .52 elseif id=="Shonisaurus" then .15 elseif marine then .36 else .29
	local function bend(name,x,y,z)
		local joint = motors[name]
		if joint then joint.Transform=A(x,y or 0,z or 0) end
	end
	local center = box.Position*V(1,0,1)
	local function pose(t)
		-- Unfold from inside the broken shell. Keep the feet above the actual tiles.
		local rise = smooth(t,SPLIT,9.18)
		local growth = .24+.76*smooth(t,SPLIT-.06,8.95)
		if model:GetScale()~=fullScale*growth then model:ScaleTo(fullScale*growth) end
		local drawBreath = smooth(t,8.85,9.32)*(1-smooth(t,9.32,9.66))
		local cry = smooth(t,9.32,9.75)*(1-smooth(t,10.83,11.88))
		local jaw = smooth(t,9.39,9.68)*(1-smooth(t,10.92,11.75))
		local shiver = cry*sin(29*t)
		local breath = sin(t*3)
		local bow = 1-rise
		local pitch = -.05*bow-.08*drawBreath+.071*cry
		local neck = -.17*bow-.17*drawBreath+.12*cry
		if tall then neck *= .74 elseif marine then neck *= .58 end
		bend("Body",pitch,.064*sin(t*2),.022*breath)
		bend("Neck",neck,.11*sin(t*2.2),0)
		bend("Neck2",neck*.55,.07*sin(t*1.6),0)
		bend("Head",-.14*bow+.095*cry+.026*shiver+.04*breath,-.08+.15*sin(t*2),.048*breath)
		bend("Jaw",restJaw*(1-jaw)-jaw*(if marine then .47 elseif tall then .32 else .51)+.022*shiver)
		for i=1,3 do
			bend("Tail"..i,-pitch*.55+.045*sin(t*3-i),.18*sin(3*t-i),0)
		end
		for _,side in {"L","R"} do
			local dir = if side=="L" then -1 else 1
			bend("ArmUpper"..side,.35*cry-.25*bow,0,dir*cry*.26)
			bend("LegUpper"..side,-pitch-.4*bow,-.064*sin(t*2),0)
			bend("LegLower"..side,.75*bow)
			bend("Foot"..side,-.35*bow)
			bend("FrontUpper"..side,-pitch+.19*bow)
			bend("FlipperFront"..side,.12*breath,0,dir*(.32*cry+.23*breath))
			bend("FlipperBack"..side,0,0,dir*.24*sin(t*3-1))
		end
		local lift = if marine then .87+.34*breath else .08
		local y = (base+lift)*growth+.37*bow-.12*drawBreath
		local root = C(up*y-center*growth)
		model.PrimaryPart.CFrame=baseCF*root
		-- Solve the head's position on this frame, before the engine applies joint transforms.
		local head = root
		for _,name in {"Body","Neck","Neck2","Neck3","Neck4","Head"} do
			local m = motors[name]
			if m then head = head*m.C0*m.Transform*m.C1:Inverse() end
		end
		return head.Position, V(0,y+growth*height*(.49-.12*bow),0)
	end
	return pose,height,marine,tall,model
end

local function egg(world,ctx,random,base)
	local source = ctx.view.egg3d
	local shell = if source then source.model:Clone() else EggModel.build((ctx.card.age or "Kreide").."_7")
	shell:PivotTo(CFrame.identity)
	local _,size=shell:GetBoundingBox()
	shell:ScaleTo(shell:GetScale()*4.3/size.Y)
	local box=shell:GetBoundingBox()
	local offset=box:Inverse()*shell:GetPivot()
	local bits = {}
	for _,p in shell:GetDescendants() do
		if p:IsA("BasePart") then
			local home = box:ToObjectSpace(p.CFrame)
			local sign = if home.Y>0 then 1 else -1
			local dir = if home.X>0 then 1 elseif home.X<0 then -1 else random:NextInteger(0,1)*2-1
			local velocity = V(dir*random:NextNumber(4,10),random:NextNumber(5,9)+sign*4,random:NextNumber(-4,5))
			table.insert(bits,{p,home,velocity,random:NextNumber(-6,6)})
		end
	end
	shell.Parent=world
	-- Branching incandescent fractures traced on the actual shell surface.
	local rays = RaycastParams.new()
	rays.FilterType=Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances={shell}
	local cracks = {}
	local function path(x,y,dx,dy,n,start)
		local last
		for i=0,n do
			local hit = workspace:Raycast(box.Position+V(x,y,-6),V(0,0,12),rays)
			local p = if hit then hit.Position-box.Position-V(0,0,.032) else nil
			if last and p then
				local shard=Instance.new("Part")
				shard.Anchored,shard.CanCollide,shard.CanQuery = true,false,false
				shard.Size=V(.049,.048,(p-last).Magnitude+.035)
				shard.Color,shard.Transparency = Color3.fromHex("FFF4B8"),1
				shard.Material=Enum.Material.Neon
				shard.Parent=world
				table.insert(cracks,{shard,CFrame.lookAt((last+p)*.5,p),start+i*.026})
			end
			last=p
			x+=dx+random:NextNumber(-.11,.11)
			y+=dy+random:NextNumber(-.13,.13)
		end
	end
	for _,item in bits do item[1].CanQuery=true end
	path(-1.42,-.15,.23,.02,13,5.63)
	path(.12,0,.04,.16,10,6.1)
	path(.22,.04,.16,-.19,7,6.18)
	path(-.6,-.08,-.06,-.17,8,6.42)
	for _,item in bits do
		local p=item[1]
		p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=true,false,false,false,true
	end
	local function update(t,pos,rot)
		local cf=base*C(pos)*rot
		local age=t-SPLIT
		if age<0 then
			shell:PivotTo(cf*offset)
		elseif shell.Parent then
			if age>1.56 then
				shell:Destroy()
			else
				for _,item in bits do
					local p,home,vel,spin=unpack(item)
					local delta = vel*age-up*(12*age*age)
					p.CFrame=cf*C(delta)*home*A(age*spin,age*spin*.6,age*2)
					p.Transparency=smooth(age,.55,1.44)
				end
			end
		end
		for _,item in cracks do
			local p=item[1]
			if age<0 and t>=item[3] then
				p.CFrame,p.Transparency=cf*item[2],0
			else
				p.Transparency=1
			end
		end
	end
	return update,shell
end

-- The terraces share the same open forecourt in each age. Use the player's age,
-- even if they hatch an egg from a different age or receive a pack in a park.
local function landing()
	local map=workspace:FindFirstChild(Map.folderName)
	if not map then return end
	local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local preview=map:GetAttribute("Mode")=="preview"
	local age=(root and Map.ageAt(root.Position,preview)) or player:GetAttribute("Age") or Map.ages[1].id
	local area=map:FindFirstChild(age)
	local lobby=area and area:FindFirstChild("Lobby")
	local ground=lobby and lobby:FindFirstChild("Ground")
	if not ground then return end
	local point=Map.getAgeOrigin(age,preview)
	local side=if root and root.Position.X>point.X then 1 else -1
	local ray=RaycastParams.new()
	ray.FilterType=Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances={ground}
	for _,x in {side*18,-side*18,0} do
		local above=point+V(x,27,Map.spawn.pos[2])
		local hit=workspace:Raycast(above,-up*40,ray)
		if hit and hit.Normal.Y>.98 then
			return C(hit.Position+up*.055),hit.Instance.Color,area
		end
	end
end

-- Restore the live camera and UI even when Reveal cancels its coroutine mid-frame.
local function takeCamera(ctx,camera,area)
	local oldType,oldFrame,oldFocus,oldFov=camera.CameraType,camera.CFrame,camera.Focus,camera.FieldOfView
	local hidden,masked={},{}
	local gui=ctx.root.Parent.Parent
	local eventScreen
	local function suspendBanner()
		-- Leave the event timer running, including any changes to Enabled.
		local banner=gui:FindFirstChild("MeteorAlert")
		if banner and banner:IsA("ScreenGui") and not eventScreen then
			eventScreen=banner
			banner.Parent=player.PlayerScripts
		end
	end
	local watcher=gui.ChildAdded:Connect(suspendBanner)
	local visible=ctx.root.Visible
	local function restore()
		watcher:Disconnect()
		if eventScreen and eventScreen.Parent==player.PlayerScripts then eventScreen.Parent=gui end
		if ctx.root.Parent then ctx.root.Visible=visible end
		for _,v in hidden do
			if v.Parent then v.Enabled=true end
		end
		for p,alpha in masked do
			if p.Parent then p.LocalTransparencyModifier=alpha end
		end
		if workspace.CurrentCamera==camera and camera.CameraType==Enum.CameraType.Scriptable then
			camera.CFrame,camera.Focus,camera.FieldOfView=oldFrame,oldFocus,oldFov
			camera.CameraType=oldType
		end
	end
	local function hide(v)
		if v and v.Enabled then
			table.insert(hidden,v)
			v.Enabled=false
		end
	end
	local function mask(folder)
		if not folder then return end
		for _,v in folder:GetDescendants() do
			if v:IsA("BasePart") then
				masked[v]=v.LocalTransparencyModifier
				v.LocalTransparencyModifier=1
			elseif v:IsA("BillboardGui") then hide(v) end
		end
	end
	local restored=false
	local function release()
		if restored then return end
		restored=true
		restore()
	end
	ctx.maid:give(release)
	ctx.root.Visible=false
	suspendBanner()
	for _,name in {"TouchGui","AttackLab","DevConsole","DrawHud","DrawOdds","DrawAnnouncements","UIStyle_hud","UIStyle_menus","DinoTutorial","DinoToasts","PortalGuide","EggPreview"} do
		local screen=gui:FindFirstChild(name)
		if screen and screen:IsA("ScreenGui") then hide(screen) end
	end
	for _,folder in {area.Lobby:FindFirstChild("Stations"),area:FindFirstChild("Fuser")} do
		for _,v in folder:GetDescendants() do
			if v:IsA("BillboardGui") and v.Name=="NameGui" then hide(v) end
		end
	end
	mask(workspace:FindFirstChild("TutorialArrow"))
	mask(workspace:FindFirstChild("CompanionModels"))
	camera.CameraType=Enum.CameraType.Scriptable
	return release
end

local function direct(ctx,screen,world,base,tile,camera)
	local random = Random.new(35017)
	local root = Instance.new("Frame")
	root.Name,root.Size,root.BackgroundTransparency = "Stage", UDim2.fromScale(1,1),1
	root.Parent=screen
	local playAudio=score(screen)
	local shell,model=egg(world,ctx,random,base)
	local reentry=Sky.reentry(world,root,model,4.3,IMPACT)
	local pose,height,marine,tall,actor=hero(ctx,base)
	local atmosphere=Sky.new(root,world,base,camera,IMPACT,SPLIT,ROAR,marine)
	local impactFx=Crater.new(world,base,tile,random,IMPACT,SPLIT,ROAR,marine)
	actor.PrimaryPart.CFrame=base*C(0,-80,0)
	actor.Parent=world
	local grade=Instance.new("ColorCorrectionEffect")
	grade.Name="HatchGrade"
	grade.Parent=camera
	ctx.maid:give(grade)
	local lens=Instance.new("DepthOfFieldEffect")
	lens.Name="HatchFocus"
	lens.NearIntensity=.08
	lens.Parent=camera
	ctx.maid:give(lens)
	-- The local key follows the subject even when a meteor event darkens the park.
	local fixture=Instance.new("Part")
	fixture.Name="Key"
	fixture.Anchored,fixture.CanCollide,fixture.CanQuery,fixture.CanTouch=true,false,false,false
	fixture.Transparency=1
	fixture.Parent=world
	local key=Instance.new("PointLight")
	key.Color=Color3.fromRGB(255,241,215)
	key.Range=16
	key.Parent=fixture
	local function render(t)
		local size=root.AbsoluteSize
		local aspect=size.X/math.max(1,size.Y)
		local fit=math.max(1,1.04/math.max(.36,aspect))
		local age=t-IMPACT
		local pos,rot,eye,target,fov,roll
		local velocity=-up
		local anchor=V(0,2.16,0)
		if t<SPLIT then
			-- Remap time on a single arc so the camera can linger on the final approach.
			local remaining=clamp((IMPACT-t)/(IMPACT-START),0,1)
			local travel=remaining*(.11+.89*remaining)
			local progress=1-travel
			local bounce=if age<0 then 0 else .64*math.abs(sin(age*8))*exp(-5*age)
			pos=anchor+APPROACH*travel+up*(ENTRY_HEIGHT*(1-progress*progress)+bounce)
			velocity=(-APPROACH-up*(2*ENTRY_HEIGHT*progress)).Unit
			local tremor=.064*exp(-math.abs(t-5.73)*9)+.092*exp(-math.abs(t-6.22)*10)+.044*smooth(t,6.35,SPLIT)
			local spin=travel*(1+.78*progress)
			rot=A(spin*14+sin(t*44)*tremor,spin*17+sin(age*4)*bounce*.23,spin*9+cos(t*36)*tremor)
			if t<.15 then
				-- Skim the limb of the atmosphere, then push into the shock front.
				local q=(t-START)/(.15-START)
				eye=pos+V(-6+11*q,3-3*q,-29+18*q)
				target=pos+V(-3.8*(1-q),-2.6+3*q,0)
				fov=43+9*q
				roll=-.19+.23*q
			elseif t<2.2 then
				local q=(t-.15)/2.05
				eye=pos+V(7-14*q,-3+7*q,-11+2.4*sin(q*math.pi)-q)
				target=pos+V(-.5+q,1.1+q,.1)
				fov=50+15*q
				roll=.49-.21*q
			elseif t<3.84 then
				-- Chase the shell down through the clouds. The plaza grows under it.
				local q=(t-2.2)/1.64
				local a=1.18-1.28*q
				local r=6+5*q
				eye=pos+V(sin(a)*r,21-9*q,-cos(a)*r)
				target=pos+V(1.1-q,-6+4.5*q,-1.4+1.4*q)
				fov=45+26*q
				roll=-.22+.33*q
			else
				local land=smooth(t,3.84,4.58)
				local push=smooth(t,4.76,6.85)
				local a=.43-.18*land-.59*push
				eye=V(sin(a),0,-cos(a))*(23-5*land-9.5*push)+up*(2.35+1.3*land-1.37*push)
				target=anchor:Lerp(pos,.84+.11*land)+up*(.78-.74*push)
				fov=62-4*land-17*push
				roll=.09*(1-land)
			end
		else
			pos,rot=anchor,CFrame.identity
			local head,body=pose(t)
			local reveal=smooth(t,SPLIT,9.36)
			local pull=smooth(t,9.64,11.82)
			local lunge=smooth(t,9.26,9.68)
			local aim=if tall then .94 else (if marine then .92 else .87)
			local framing=body:Lerp(head,aim)
			local tight=if tall then 5.1 elseif marine then 9.8 else 8.4
			local wide=(if marine then 19.2 elseif tall then 16.6 else 17.4)-5.2*(1-smooth(t,SPLIT,8.3))
			local yaw=-.88+reveal*.21+pull*1.48
			local range=wide+(tight-wide)*reveal*(1-pull)+lunge*(1-pull)*1.32+1.1*sin(pull*math.pi)
			target=anchor:Lerp(body,smooth(t,SPLIT,7.94)):Lerp(framing,reveal*(1-pull))
			target+=up*(.04+.13*lunge+.48*pull+.68*sin(pull*math.pi))
			local low=if marine then .34 else .21
			local eyeY=math.max(1,height*low+(head.Y-height*low-.82)*reveal*(1-pull))
			eye=V(target.X,eyeY,target.Z)+V(sin(yaw),0,-cos(yaw))*range
			roll=-.057*(1-reveal)+.037*lunge*(1-pull)
			fov=43+6*lunge-6*pull
		end
		local shake=(if age<0 then .007*smooth(t,-.1,1.48) else .059*exp(-age*4.35))
			+.024*exp(-math.abs(t-SPLIT)*6)+.017*exp(-math.abs(t-ROAR)*2)
		fov=math.min(104,math.deg(2*math.atan(math.tan(math.rad(fov*.5))*fit)))
		camera.FieldOfView=fov
		camera.CFrame=base*CFrame.lookAt(eye,target)*A(shake*sin(83*t),shake*sin(57*t),roll+shake*cos(67*t))
		camera.Focus=base*C(target)
		lens.FocusDistance=(eye-target).Magnitude
		lens.FarIntensity=.05+.58*smooth(t,4.35,5.46)-.34*smooth(t,10.4,11.88)
		lens.InFocusRadius=7-3.3*smooth(t,4.48,6.4)+1.6*smooth(t,9.6,11)
		local dusk=math.max(smooth(Lighting.ClockTime,16.95,17.75),1-smooth(Lighting.ClockTime,5.7,7))
		local focus=if t<SPLIT then base*pos else camera.Focus.Position
		fixture.Position=focus+camera.CFrame:VectorToWorldSpace(V(-4,3.5,4.2))
		key.Brightness=.27+1.95*dusk+.18*(1-smooth(t,1.75,3.25))
		local eclipse=smooth(t,1.8,3.95)*(1-smooth(t,7.2,10.6))
		local pressure=exp(-math.abs(age)*5)+.66*exp(-math.abs(t-SPLIT)*6)+.4*exp(-math.abs(t-ROAR)*4)
		grade.Contrast=.065+.09*eclipse+.12*pressure
		grade.Saturation=-.055-.16*eclipse+.16*pressure
		grade.TintColor=Color3.fromRGB(204,222,255):Lerp(Color3.fromRGB(234-39*eclipse,242-26*eclipse,255),smooth(t,-.65,.18))
		grade.Brightness=-.055-.038*eclipse+.16*pressure+.075*dusk
		shell(t,pos,rot)
		reentry(t,camera,base*pos,base:VectorToWorldSpace(velocity))
		impactFx(t)
		atmosphere(t,pos)
		playAudio(t)
	end
	return render,grade,lens
end

function Film.play(ctx)
	local camera=workspace.CurrentCamera
	local base,tile,area=landing()
	if not camera or not base or camera.CameraType==Enum.CameraType.Scriptable then return false end
	local screen=ctx.maid:give(Instance.new("ScreenGui"))
	screen.Name="SecretHatch"
	screen.ResetOnSpawn=false
	screen.ScreenInsets=Enum.ScreenInsets.None
	screen.ClipToDeviceSafeArea=false
	screen.DisplayOrder=ctx.root.Parent.DisplayOrder+1000
	screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
	screen.Parent=ctx.root.Parent.Parent
	local world=ctx.maid:give(Instance.new("Folder"))
	world.Name="SecretHatchFX"
	world.Parent=workspace
	local release,grade,lens
	local finished=false
	local function finish()
		if finished then return end
		finished=true
		if release then release() end
		if grade then grade:Destroy() end
		if lens then lens:Destroy() end
		world:Destroy()
	end
	local ok,err=pcall(function()
		local render
		render,grade,lens=direct(ctx,screen,world,base,tile,camera)
		release=takeCamera(ctx,camera,area)
		ctx.stopMusic()
		local start=os.clock()
		repeat
			if ctx.skipped or ctx.finalized or ctx.view.destroyed or workspace.CurrentCamera~=camera then return end
			local t=START+os.clock()-start
			render(t)
			if t>=END then break end
			RunService.RenderStepped:Wait()
		until false
		ctx.view:finish()
		ctx.view:popLabels()
		local wash=Instance.new("Frame")
		wash.BackgroundColor3=Color3.fromRGB(255,252,229)
		wash.BorderSizePixel=0
		wash.Size=UDim2.fromScale(1,1)
		wash.Parent=screen
		screen.Stage:Destroy()
		finish()
		local fade=os.clock()
		repeat
			wash.BackgroundTransparency=smooth(os.clock()-fade,0,.32)
			RunService.RenderStepped:Wait()
		until os.clock()-fade>=.32
	end)
	finish()
	screen:Destroy()
	if not ok then warn("[SecretHatch] "..tostring(err)) end
	return ok
end

return Film
