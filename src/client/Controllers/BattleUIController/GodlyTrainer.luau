--!nonstrict
-- Pose a private, inert copy of the attacking trainer. No tracks on the real character.
local Players = game:GetService("Players")
local Trainer = {}
local CF, A, V = CFrame.new, CFrame.Angles, Vector3.new

local function copy(arena, ref)
	local actor = arena.avatars and arena.avatars[ref]
	local source = actor and actor.model
	local spec = arena.avatarSpecs and arena.avatarSpecs[ref]
	if not source and spec and spec.userId and spec.userId>0 then
		local owner=Players:GetPlayerByUserId(spec.userId)
		source=owner and owner.Character
	end
	if not source and (arena.yourRef == ref or not arena.yourRef) then source = Players.LocalPlayer.Character end
	if not source then return end
	local arch = source.Archivable
	source.Archivable = true
	local ok, m = pcall(source.Clone,source)
	source.Archivable = arch
	if not ok or not m then return end
	local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
	if not root or not m:FindFirstChild("Head") then m:Destroy() return end
	for _,x in m:GetDescendants() do
		if x:IsA("LuaSourceContainer") or x:IsA("Sound") or x:IsA("ForceField") or x:IsA("Tool")
			or x:IsA("LayerCollector") or x:IsA("Animator") or x:IsA("Highlight") or x:IsA("ParticleEmitter")
			or x:IsA("Trail") or x:IsA("Beam") or x:IsA("Light") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			x.Anchored=true
			x.LocalTransparencyModifier=0
			x.CanCollide=false
			x.CanTouch=false
			x.CanQuery=false
		elseif x:IsA("Humanoid") then
			x.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	m.PrimaryPart=root
	local foot=m:FindFirstChild("LeftFoot") or m:FindFirstChild("Left Leg") or m:FindFirstChild("LeftLeg")
	local height=foot and m.Head.Position.Y-foot.Position.Y+(foot.Size.Y+m.Head.Size.Y)*.5 or 5
	m:ScaleTo(m:GetScale()*5.4/math.clamp(height,3,9))
	return m
end

function Trainer.make(scene,arena,ref,opponent)
	local m=copy(arena,ref)
	if not m then return end
	local root=m.PrimaryPart
	m:PivotTo(CF())
	local origin=root.CFrame
	local bind={}
	local extras={}
	for _,p in m:GetDescendants() do
		if p:IsA("BasePart") then
			bind[p]=origin:ToObjectSpace(p.CFrame)
			if p.Parent:IsA("BasePart") then
				extras[p]={p.Parent,p.Parent.CFrame:ToObjectSpace(p.CFrame)}
			elseif p.Name=="EyeL" or p.Name=="EyeR" or p.Name=="Crown" or p.Name=="Cap" or p.Name=="Brim" then
				extras[p]={m.Head,m.Head.CFrame:ToObjectSpace(p.CFrame)}
			elseif p.Parent:IsA("Accessory") then
				local weld=p:FindFirstChild("AccessoryWeld")
				local base=weld and weld.Part1 or m.Head
				extras[p]={base,base.CFrame:ToObjectSpace(p.CFrame)}
			end
		end
	end
	local function pose(parent,child,attachment,pivot)
		if not parent or not child then return function() end end
		local socket=parent:FindFirstChild(attachment.."RigAttachment")
		local center=socket and socket.WorldPosition or (child.CFrame*pivot).Position
		local joint=CF(center)
		local from,to=parent.CFrame:ToObjectSpace(joint),joint:ToObjectSpace(child.CFrame)
		return function(rotation) child.CFrame=parent.CFrame*from*rotation*to end
	end
	local torso=m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or root
	local pelvis=m:FindFirstChild("LowerTorso") or root
	local waist=pose(pelvis,torso,"Waist",CF(0,-.7,0))
	local neck=pose(torso,m.Head,"Neck",CF(0,-.54,0))
	local arms,legs={},{}
	for i,side in {"Left","Right"} do
		local up=m:FindFirstChild(side.."UpperArm") or m:FindFirstChild(side.." Arm") or m:FindFirstChild(side.."Arm")
		local low=m:FindFirstChild(side.."LowerArm")
		arms[i]={pose(torso,up,side.."Shoulder",CF(0,.72,0)),pose(up,low,side.."Elbow",CF()),pose(low,m:FindFirstChild(side.."Hand"),side.."Wrist",CF())}
		local thigh=m:FindFirstChild(side.."UpperLeg") or m:FindFirstChild(side.." Leg") or m:FindFirstChild(side.."Leg")
		local shin=m:FindFirstChild(side.."LowerLeg")
		legs[i]={pose(pelvis,thigh,side.."Hip",CF(0,.91,0)),pose(thigh,shin,side.."Knee",CF()),pose(shin,m:FindFirstChild(side.."Foot"),side.."Ankle",CF())}
	end
	local face=m.Head:FindFirstChildWhichIsA("FaceControls")
	m.Parent=scene.stage
	if opponent then scene.prisoner=m else scene.trainer=m end
	local hands={}
	for _,side in {"Left","Right"} do
		local hand=m:FindFirstChild(side.."Hand") or m:FindFirstChild(side.." Arm") or m:FindFirstChild(side.."Arm")
		if hand then table.insert(hands,hand) end
	end
	return function(t,rise,call,talk,walk)
		local bend=1-rise
		local base=if walk then walk.frame else scene.trainerPivot*A(0,math.pi+.04+.82*call,0)
		for p,cf in bind do p.CFrame=base*cf end
		if walk then
			local step,stride,alarm,fall=walk.phase,walk.stride,walk.alarm,walk.fall
			local sway=math.sin(step)*stride
			local chained=scene.angel
			local land=walk.land or 0
			-- Absorb the impact on one knee, then hold the defeated pose.
			waist(A(-.13*stride+.19*alarm+.1*fall*math.sin(t*8)-.61*land,.13*sway,.055*sway))
			neck(A(.13+walk.look*.42-alarm*.47-.2*fall-.51*land,.13*math.sin(t*3)+.34*alarm,0))
			for i,arm in arms do
				local sign=i*2-3
				local swing=sway*sign
				local motion=if chained then .58+swing*.14 else -.49*swing+.08
				local shoulder=motion+.32*alarm+fall*(1.22+.34*math.sin(t*8+i*3))
				local elbow=(chained and 1.08 or .4)+.4*alarm-.38*fall
				arm[1](A(shoulder*(1-land)+land*.51,0,sign*(.14+.38*alarm+.75*fall)))
				arm[2](A(elbow*(1-land)+land*.31,0,0))
				arm[3](A(0,0,0))
				local leg=legs[i]
				local lift=math.max(0,math.cos(step)*sign)*stride
				local knee=if i==1 then 1.44 else .09
				leg[1](A(.53*swing+lift*.48+fall*(.35+.54*math.sin(8*t+3*i))+land*knee,0,sign*(.06+.2*alarm)))
				leg[2](A(-lift*.85-.13*stride-.74*fall-1.54*land,0,0))
				leg[3](A(.38*lift+.26*fall+.1*land,0,0))
			end
		else
			waist(A(-.56*bend+.04*math.sin(5*t),-.17+.35*call,.075*bend))
			neck(A(-.47*bend+.13*rise+.045*math.sin(t*5),.15+.11*call,.09*bend))
			for i,chain in arms do
				local sign=i*2-3
				chain[1](A((i==2 and .4+1.47*call or .17-.55*call)+.35*bend,0,sign*(.1+.21*bend+.27*call)))
				chain[2](A(if i==2 then 1.51-1.37*call else .24+.18*bend,0,0))
				chain[3](A(0,0,0))
				local leg=legs[i]
				local swing=if i==1 then 1.48 else .14
				leg[1](A(swing*bend+sign*.13,0,.1*sign))
				leg[2](A(-1.56*bend,0,0))
				leg[3](A((1.56-swing)*bend,0,0))
			end
		end
		local y=math.huge
		for _,p in m:GetChildren() do
			if p:IsA("BasePart") and p~=root then
				local cf=p.CFrame
				local extent=math.abs(cf.XVector.Y)*p.Size.X+math.abs(cf.YVector.Y)*p.Size.Y+math.abs(cf.ZVector.Y)*p.Size.Z
				y=math.min(y,p.Position.Y-extent*.5)
			end
		end
		local offset=V(0,base.Position.Y-y,0)
		for p in bind do if not extras[p] then p.CFrame+=offset end end
		for p,item in extras do p.CFrame=item[1].CFrame*item[2] end
		if face and walk then
			local shock=math.max(walk.alarm,walk.fall)
			face.LeftLipCornerPuller=0
			face.RightLipCornerPuller=0
			face.LeftLipCornerDown=.4
			face.RightLipCornerDown=.4
			face.LeftInnerBrowRaiser=.25+.6*shock
			face.RightInnerBrowRaiser=.25+.6*shock
			face.LeftEyeUpperLidRaiser=shock
			face.RightEyeUpperLidRaiser=shock
			face.JawDrop=.06+shock*.76
		elseif face then
			face.JawDrop=if talk then .29+.24*math.sin(27*t) else .025
		end
		if walk then
			local wrists={}
			for i,p in hands do
				wrists[i]=p.CFrame*CF(0,if p.Name:find("Hand") then .22 else -.64,0)
			end
			return m.Head.Position,wrists,torso.Position
		end
		return scene.rays:at(m.Head.Position)
	end
end

return Trainer
