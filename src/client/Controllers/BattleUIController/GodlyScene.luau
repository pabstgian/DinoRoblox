--!nonstrict
-- A cinematic is a local view of an already accepted super. Combat, targeting,
-- the final result and damage stay in BattleService. No remote or inventory grants.
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local Shared=game:GetService("ReplicatedStorage").Shared
local GameData=require(Shared.Data)
local Anims=require(Shared.Animations)
local Clock=Anims.Clock
local Super=require(Shared.Config.Battle).super
local Stage=require(script.Parent.GodlyStage)
local Verdict=require(script.Parent.GodlyVerdict)
local Trainer=require(script.Parent.GodlyTrainer)
local V,CF,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local sin,cos,pi=math.sin,math.cos,math.pi
local player=Players.LocalPlayer
local Scene={release=Super.windupSeconds}
local white=RGB(255,251,239)
local black=RGB(3,3,9)
local duration=Super.godlySceneSeconds
local function unit(t) return math.clamp(t,0,1) end
local function rise(t,a,b)
	local x=unit((t-a)/(b-a))
	return x*x*(3-2*x)
end
local function pulse(t,at,len) return unit(1-(t-at)/len)*(if t>=at then 1 else 0) end
local function create(kind,parent,props)
	local x=Instance.new(kind)
	for k,v in props do x[k]=v end
	x.Parent=parent
	return x
end

local function overlays(s)
	local gui=create("ScreenGui",player.PlayerGui,{Name="GodlyLastStand",ScreenInsets=Enum.ScreenInsets.None,ClipToDeviceSafeArea=false,DisplayOrder=3800,
		ResetOnSpawn=false,ZIndexBehavior=Enum.ZIndexBehavior.Global})
	s.gui=gui
	local function frame(color,x,y,w,h,z)
		return create("Frame",gui,{BackgroundColor3=color,BorderSizePixel=0,Size=UDim2.fromScale(w,h),
			Position=UDim2.fromScale(x,y),ZIndex=z})
	end
	local function words(size,y,color,face)
		local lab=create("TextLabel",gui,{Size=UDim2.fromScale(.92,size),AnchorPoint=Vector2.new(.5,.5),
			Position=UDim2.fromScale(.5,y),Font=face,TextScaled=true,TextColor3=color,BackgroundTransparency=1,
			ZIndex=8,Text="",AutoLocalize=false,TextWrapped=true})
		create("UIStroke",lab,{Color=black,Thickness=2.3,Transparency=.13})
		return lab
	end
	frame(black,0,0,1,.075,5)
	frame(black,0,.925,1,.075,5)
	local fog=frame(black,0,.57,1,.38,3)
	create("UIGradient",fog,{Rotation=90,Transparency=NumberSequence.new(1,.18)})
	local caption=words(.049,.847,white,Enum.Font.GothamBold)
	local speaker=words(.025,.792,s.main,Enum.Font.GothamBold)
	local name=words(.033,.681,s.main,Enum.Font.GothamBold)
	local move=words(.104,.763,white,Enum.Font.GothamBlack)
	local line=frame(s.main,.36,.836,.28,.003,8)
	local flash=frame(black,0,0,1,1,15)
	local streaks={}
	local rng=Random.new(836)
	for i=1,52 do
		local ray=frame(if i%3==0 then s.main else white,0,0,.12,.002,2)
		ray.AnchorPoint=Vector2.new(.5,.5)
		streaks[i]={ray,rng:NextNumber(.12,.59),rng:NextNumber(.001,.005)}
	end
	s.lines=if s.angel then {
		{.62,2.96,"I can barely stand."},
		{3.13,5.74,"But I won't give up!"},
		{6.29,9.02,"Aureon! Bring back the light!"},
	} else {
		{.62,2.96,"Do you hear that?"},
		{3.13,5.74,"One last heartbeat."},
		{6.29,9.02,"Malgrath! Devour the sun!"},
	}
	name.Text=if s.angel then "A U R E O N" else "M A L G R A T H"
	move.Text=string.upper(GameData.getSpecial(s.id).name)
	local spec=s.arena.avatarSpecs and s.arena.avatarSpecs[s.ref]
	local who=spec and spec.name or player.DisplayName
	return function(t,blow)
		local text=""
		for _,l in s.lines do if t>=l[1] and t<l[2] then text=l[3] end end
		caption.Text=text
		speaker.Text=if text~="" then string.upper(who) else ""
		local title=t>10.15 and t<12.36
		name.Visible=title
		move.Visible=title
		line.Visible=title
		fog.Visible=t<9.1 or title
		if title then
			local k=rise(t,10.15,10.42)
			move.Position=UDim2.fromScale(.5-.11*(1-k),.763)
			line.Size=UDim2.fromScale(.5*k,.003)
			line.Position=UDim2.fromScale(.5-.25*k,.836)
		end
		local aspect=gui.AbsoluteSize.X/math.max(gui.AbsoluteSize.Y,1)
		for i,item in streaks do
			local p=item[1]
			p.Visible=blow>.01
			if p.Visible then
				local a=i*2.4
				local x,y=cos(a),sin(a)
				local r=.64-.11*((t*4+item[2])%1)
				p.Rotation=math.deg(math.atan2(y,x*aspect))
				p.Position=UDim2.fromScale(.5+r*x,.5+r*y)
				p.Size=UDim2.fromScale(item[2]*blow,item[3])
				p.BackgroundTransparency=.34+.46*(1-blow)
			end
		end
		local cut=math.max(pulse(t,5.68,.42),pulse(t,10.13,.22),pulse(t,12.36,.42),pulse(t,21.5,.25),pulse(t,25.96,.28),rise(t,duration-.53,duration))
		flash.BackgroundColor3=if t<5 then black else white
		flash.BackgroundTransparency=1-math.max(1-rise(t,0,.48),cut*.92)
		return text~=""
	end
end

local function setup(s,view)
	local arena=s.arena
	local actor=s.actor
	local pet=actor.model
	s.stage=create("Folder",arena.folder,{Name="GodlyStage"})
	local drawWorld=Stage.build(s)
	local f=s.rays
	local pose=Trainer.make(s,arena,s.ref)
	-- The trainer is posed beside the wing for the close-up. Hide only the
	-- redundant standing copy in the back row, never the player's character.
	local avatar=arena.avatars[s.ref]
	if pose and avatar and avatar.model then
		for _,p in avatar.model:GetDescendants() do
			if p:IsA("BasePart") then
				s.parts[p]=p.LocalTransparencyModifier
				p.LocalTransparencyModifier=1
			end
		end
	end
	for _,a in arena.actors do
		for _,g in a.model:GetDescendants() do
			if g:IsA("BillboardGui") and g.Enabled then
				g.Enabled=false
				table.insert(s.hidden,g)
			end
		end
	end
	local drawOverlay=overlays(s)
	local camera=workspace.CurrentCamera
	s.camera=camera
	local drawVerdict=Verdict(s)
	s.before={camera.CFrame,camera.Focus,camera.FieldOfView}
	s.bloom=create("BloomEffect",camera,{Threshold=1.12,Intensity=.42,Size=32})
	s.grade=create("ColorCorrectionEffect",camera,{Contrast=.1})
	local ok,updateAudio,stopAudio=pcall(function()
		return require(script.Parent.GodlyAudio)(s.stage,s.angel,duration)
	end)
	if ok then
		s.stopAudio=stopAudio
	else
		warn("[Godly] Audio unavailable: "..tostring(updateAudio))
		updateAudio=nil
	end
	for _,g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and (g.Name=="BattleViewUI" or g.Name=="UIStyle_battle" or g.Name=="AttackLab" or g.Name=="AttackFxScreen") then
			g.Enabled=false
			table.insert(s.hidden,g)
		end
	end
	-- The live event controller can create or enable its banner mid-shot.
	-- Keep its own timer and visibility state intact while it is offscreen.
	local function holdBanner(g)
		if g and g.Name=="MeteorAlert" and g:IsA("ScreenGui") and not s.closed then
			s.banner=g
			g.Parent=player.PlayerScripts
		end
	end
	s.bannerWatch=player.PlayerGui.ChildAdded:Connect(holdBanner)
	local banner=player.PlayerGui:FindFirstChild("MeteorAlert")
	if banner then holdBanner(banner) end
	local angle=if s.angel then -1 else 1
	local hero=V(-11,0,23)
	local function shot(from,target,fov,tilt,shake,t)
		local correction=math.max(1,1.46*camera.ViewportSize.Y/math.max(camera.ViewportSize.X,1))
		local bump=V(math.noise(t*32,1),math.noise(3,t*38),0)*shake
		camera.FieldOfView=math.min(86,math.deg(2*math.atan(math.tan(math.rad(fov/2))*correction)))
		camera.CFrame=CFrame.lookAt(f:world(from+bump),f:world(target))*A(0,0,tilt)
		camera.Focus=CF(f:world(target))
	end

	return function(t)
		local power=rise(t,4.62,6.02)
		local castPower=rise(t,9,10.56)
		local rush=math.max(pulse(t,5.68,.82),pulse(t,10.13,.6),pulse(t,12.36,.47),pulse(t,21.51,.58),rise(t,22.6,25.88)*(1-rise(t,25.9,26.65)))
		if updateAudio then updateAudio(t) end
		holdBanner(player.PlayerGui:FindFirstChild("MeteorAlert"))
		local speaking=drawOverlay(t,rush)
		if t>=12.36 then
			if not s.crossed then
				s.crossed=true
				actor.root.CFrame=actor.basePivot*actor.holdOffset
				actor.dirty=true
				f:begin()
				f:finish()
				if s.eclipse then s.eclipse.Transparency=1 end
			end
			drawVerdict(t)
			return
		end
		local stand=rise(t,2.65,5.23)
		local command=rise(t,5.22,5.98)*(1-rise(t,8.6,9.4))
		local head=pose and pose(t,stand,command,speaking) or hero+V(0,4,0)
		local air=rise(t,6.87,10.08)
		local lift=air*((s.angel and 15 or 8)+.85*sin(t*3))
		s.lift=lift
		-- The normal arena still owns each combatant's slot and all hit logic.
		-- Apply a reversible, client-only rise to the actual rig.
		actor.root.CFrame=actor.basePivot*CF(0,lift*f.scale,air*1.4*f.scale)*A(.082*air,.13*air,0)
		if not s.roared and t>=5.18 then s.roared=true Anims.play(pet,"Roar") end
		if not s.fired and t>=9.09 then
			s.fired=true
			Anims.play(pet,"Super",{impactTime=3.15})
		end
		drawWorld(t,power,castPower)
		local dim=unit((2.25-game.Lighting.Brightness)*1.45)
		local night=rise(t,4.18,6.36)*(1-.84*dim)
		local tint=if s.angel then RGB(141,194,252) else RGB(211,128,160)
		s.grade.TintColor=RGB(246,246,255):Lerp(tint,night)
		s.grade.Saturation=-.78*(1-stand)-night*.22
		s.grade.Brightness=-.029*(1-stand)-.102*night+.038*dim
		s.grade.Contrast=.04+.109*night+.067*rush-.09*dim
		s.bloom.Intensity=.09+.19*power
		local shake=.033+.34*rush
		if t<2.95 and pose then
			local k=rise(t,0,3.26)
			shot(hero+V(-6+3.4*k,1.6+.13*k,12-5*k)/f.scale,head-V(0,.8/f.scale,0),38,-.054+.06*k,shake*.59,t)
		elseif t<5.68 and pose then
			local k=unit((t-2.95)/2.73)
			shot(head+V(2.23-2.28*k,.26-.62*k,3.84+.52*k)/f.scale,head-V(0,.29/f.scale,0),36,.045-.09*k,shake*.48,t)
		elseif t<8.87 then
			local k=rise(t,5.68,8.98)
			local eye=V(-6+54*k,5+10*k,69+10*k)
			local look=V(-4+6*k,22+lift*.88,2)
			shot(eye,look,57-6*k,-.063+.1*k,shake,t)
		elseif t<10.13 then
			local target=f:at(pet.Head.Position)
			local k=(t-8.87)/1.26
			shot(target+V(17-9*k,6-6*k,28),target+V(4,1,0),36,-.10,shake,t)
		else
			local k=(t-10.13)/2.23
			shot(V(56-24*k,14+10*k,79+5*k),V(-4,lift+23,0),56,.086*angle-.046*k,shake,t)

		end
	end
end

function Scene.stop(view,ref)
	local s=view.godlyScene
	if not s or (ref and s.ref~=ref) then return end
	view.godlyScene=nil
	if s.arena.godlyScene==s then s.arena.godlyScene=nil end
	s.closed=true
	if s.stopAudio then s.stopAudio() end
	if s.connection then s.connection:Disconnect() end
	if s.bannerWatch then s.bannerWatch:Disconnect() end
	if s.banner and s.banner.Parent==player.PlayerScripts and player:FindFirstChildOfClass("PlayerGui") then
		s.banner.Parent=player.PlayerGui
	end
	if s.before and workspace.CurrentCamera==s.camera and not s.arena.destroyed then
		s.camera.CFrame,s.camera.Focus,s.camera.FieldOfView=s.before[1],s.before[2],s.before[3]
	end
	for _,g in s.hidden do if g.Parent then g.Enabled=true end end
	for part,value in s.parts do if part.Parent then part.LocalTransparencyModifier=value end end
	if s.actor.root.Parent then
		s.actor.root.CFrame=s.actor.basePivot*s.actor.holdOffset
		s.actor.dirty=true
		if s.roared then Anims.stop(s.actor.model,"Roar",.1) end
		if s.fired then Anims.stop(s.actor.model,"Super",.08) end
	end
	for _,key in {"grade","bloom","gui","stage"} do if s[key] then s[key]:Destroy() end end
end

function Scene.start(view,ref,remaining)
	local arena=view.arena
	local actor=arena.actors[ref]
	local id=actor and actor.model:GetAttribute("DinoId")
	if (id~="Aureon" and id~="Malgrath") or arena.spectator or remaining<=Scene.release+.2 then return false end
	local target
	for _,unit in view.state.order do
		local other=arena.actors[unit.ref]
		if other and unit.onField and not unit.defeated and not other.dying and other.side~=actor.side then
			target=other
			break
		end
	end
	if not target then return false end
	Scene.stop(view)
	local angel=id=="Aureon"
	local s={id=id,angel=angel,ref=ref,arena=arena,hidden={},parts={},actor=actor,target=target,
		main=angel and RGB(255,184,54) or RGB(255,43,32),second=angel and RGB(42,222,255) or RGB(255,98,19)}
	view.godlyScene=s
	arena.godlyScene=s
	local startClock=Clock.now()
	local startReal=os.clock()
	local untilRelease=remaining-Scene.release
	local ok,render=pcall(setup,s,view)
	if not ok then
		Scene.stop(view)
		warn("[Godly] "..tostring(render))
		return false
	end
	local function frame()
		local elapsed=if view.ids then Clock.now()-startClock else os.clock()-startReal
		if view.arena~=arena or arena.destroyed or not s.gui.Parent or elapsed>=untilRelease or workspace.CurrentCamera~=s.camera
			or arena.actors[ref]~=actor or arena.actors[target.ref]~=target or not actor.model.Parent or not target.model.Parent then
			Scene.stop(view,ref)
			return
		end
		local t=math.max(0,elapsed+duration-untilRelease)
		local worked,err=pcall(render,t)
		if not worked then
			Scene.stop(view,ref)
			warn("[Godly] "..tostring(err))
		end
	end
	s.connection=RunService.RenderStepped:Connect(frame)
	frame()
	return true
end

return Scene
