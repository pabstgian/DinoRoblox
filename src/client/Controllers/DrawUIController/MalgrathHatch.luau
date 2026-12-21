-- The Last Seal. All motion is sampled from the director's clock, including debris.
local V,C,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local sin,cos,pi,exp=math.sin,math.cos,math.pi,math.exp
local up=Vector3.yAxis
local tau=2*pi
local burst,roar=6.82,10.46
local function sat(x) return math.clamp(x,0,1) end
local function ease(x,a,b)
	local k=sat((x-a)/(b-a))
	return k*k*(3-2*k)
end
local function hit(t,start,fall)
	return if t>=start then exp(-fall*(t-start)) else 0
end
local function radial(a) return V(sin(a),0,cos(a)) end
local coal,iron,ash,brass=RGB(28,18,37),RGB(65,41,59),RGB(101,55,65),RGB(193,106,56)
local scarlet,orange,hot=RGB(252,37,13),RGB(255,115,19),RGB(255,222,112)
local function build(stage)
	local camera,world,origin,model=stage.camera,stage.world,stage.origin,stage.model
	local rng=Random.new(52309)
	local function part(name,size,cf,color,lit,parent,shape)
		local p=Instance.new("Part")
		p.Name=name
		p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=true,false,false,false,false
		if shape then p.Shape=shape end
		p.Size,p.CFrame,p.Color=size,cf+origin,color
		p.Material=if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Parent=parent or world
		return p
	end
	local function link(name,a,b,w,d,col,glow,parent)
		return part(name,V(w,d,(a-b).Magnitude+.015),CFrame.lookAt((a+b)*.5,b),col,glow,parent)
	end
	local function group(name)
		local m=Instance.new("Model")
		m.Name=name
		m.Parent=world
		return m
	end
	local function disc(name,r,h,y,col,glow)
		return part(name,V(h,2*r,2*r),C(0,y,0)*A(0,0,pi/2),col,glow,nil,Enum.PartType.Cylinder)
	end
	local function lamp(carrier,color,range)
		local p=Instance.new("PointLight")
		p.Color,p.Range,p.Brightness,p.Parent=color,range,0,carrier
		return p
	end

	-- A volcanic caldera bounded by broken basalt lancets.
	part("Vault",V(240,1,240),C(0,94,0),coal,true)
	for i=0,7 do
		local a=i*tau/8
		part("Smoke",V(88,140,1),C(radial(a)*100+up*37)*A(0,a,0),RGB(45,12,34),true)
	end
	disc("Magma",92,1,-4.5,RGB(221,43,8),true)
	disc("Basalt",84,.9,-4,RGB(57,15,33),true)
	for i=0,33 do
		local a=i*tau/34
		local h=rng:NextNumber(9,31)
		local r=rng:NextNumber(47,67)
		local cf=C(radial(a)*r)*A(0,a,0)
		part("Crag",V(12,h+4,10),cf*C(0,h*.5-2,0)*A(0,.55,rng:NextNumber(-.28,.28)),RGB(20,10,27),true)
	end
	for i=0,13 do
		local a=i*tau/14
		local cf=C(radial(a)*48)*A(0,a,0)
		local h=if i%2==0 then 17 else 12
		part("Buttress",V(3,h+4,3),cf*C(0,h*.5-2,0)*A(0,pi/4,0),coal)
		part("Spire",V(1.8,h+7,1.8),cf*C(0,(h+7)/2-1,0)*A(0,pi/4,0),coal)
		part("Vein",V(.13,h+1,.13),cf*C(0,h*.5,-2.1),RGB(194,40,23),true)
		for _,s in {-1,1} do
			local tip=radial(a+s*pi/14)*48+up*(h+5)
			link("Arch",cf.Position+up*(h-2),tip,1,1.25,iron)
		end
	end

	-- The eclipse is a real disc in the distance with an incandescent corona.
	local moon=group("RedEclipse")
	local function sun(name,r,z,color)
		return part(name,V(.38,2*r,2*r),C(0,0,z)*A(0,pi/2,0),color,true,moon,Enum.PartType.Cylinder)
	end
	sun("Outer",12.25,0,RGB(156,19,15))
	sun("Corona",11.7,-.35,scarlet)
	sun("Rim",11.18,-.71,hot)
	local veil=sun("Eclipse",10.93,-1.08,RGB(26,5,21))
	for i=0,27 do
		local a=i*tau/28
		local h=if i%7==0 then 6 elseif i%2==0 then 2.5 else .8
		part("Flare",V(.22,h,.14),A(0,0,a)*C(0,12.6+h/2,0),orange,true,moon)
	end
	moon.WorldPivot=C(origin)
	local lava=disc("Pool",11.4,.28,-.68,scarlet,true)
	local fire=lamp(lava,orange,25)
	disc("Pit",10,.22,-.6,RGB(36,7,21),true)
	disc("Rim",6.75,.22,-.35,orange,true)
	disc("Dais",6.56,.55,-.31,coal)
	local stones={}
	for i=0,15 do
		local a=tau*i/16
		local cf=A(0,a,0)*C(0,-.7,8.3)
		local p=part("Seal",V(2.72,1.64,3.42),cf,if i%2==0 then iron else coal)
		stones[i+1]={p,cf,a}
	end
	local rings={}
	for i=1,3 do
		local m=group("ShockFront")
		for j=1,22 do
			part("Shock",V(2.84,.085,.24),A(0,tau*j/22,0)*C(0,0,10),if i==1 then orange else scarlet,true,m)
		end
		m.WorldPivot=C(origin)
		rings[i]=m
	end

	-- Individual obsidian plates surround an inner molten shell. Every plate flies free.
	local egg=group("ThePrison")
	local shards,core={},{}
	local center=V(0,4.3,0)
	local bands={1.22,1.91,2.17,2.16,1.95,1.58,1.11,.54}
	local function shard(p,a)
		local cf=p.CFrame-origin
		table.insert(shards,{p,cf,radial(a)*rng:NextNumber(8,19)+up*rng:NextNumber(6,22),rng:NextNumber(-7,7)})
	end
	for j,r in bands do
		local y=(j-4.5)*.72
		local tilt=math.atan(((bands[j+1] or 0)-(bands[j-1] or .4))/1.44)
		core[j]=part("Melt",V(.8,2*r,2*r),C(0,y,0)*A(0,0,pi/2),orange,true,egg,Enum.PartType.Cylinder)
		for i=0,7 do
			local a=tau*i/8+j*.073
			local cf=A(0,a,0)*C(0,y,r-.06)*A(tilt,0,0)
			local p=part("Plate",V(r*.801,.67/cos(tilt),.36),cf,if (j+i)%3==0 then iron else coal,false,egg)
			shard(p,a)
		end
	end
	local heart=lamp(core[4],orange,14)
	-- Forked crown and fire diamond.
	for _,s in {-1,1} do
		local a=V(.9*s,1.45,-1.2)
		local b=V(1.78*s,2.47,-1.05)
		local c=V(1.57*s,3.47,-.75)
		shard(link("Horn",a,b,.47,.47,brass,false,egg),s*1.3)
		shard(link("Tip",b,c,.28,.28,scarlet,true,egg),s*1.3)
	end
	for i=1,2 do
		local d=if i==1 then .97 else .64
		shard(part("Eye",V(d,d,.24),C(0,.02,-2.24-i*.16)*A(0,0,pi/4),if i==1 then brass else hot,i==2,egg),pi)
	end
	egg.WorldPivot=C(origin)
	local chains={}
	for i,a in {-.97,1.86,.97,-1.86} do
		local dir=radial(a)
		local anchor=dir*9.25+up*(if i==1 or i==3 then 6.8 else 2.55)
		local h=anchor.Y
		part("Pylon",V(1.35,h+1,1.35),C(anchor.X,h*.5,anchor.Z)*A(0,a+.7,0),iron)
		part("Clasp",V(1.64,.28,1.64),C(anchor)*A(0,a+.7,0),orange,true)
		local from=center+dir*2
		local links={}
		for k=0,6 do
			local m=group("Shackle")
			for _,s in {-1,1} do
				part("Bar",V(.14,.14,1.14),C(.245*s,0,0),brass,false,m)
				part("Bar",V(.59,.14,.15),C(0,0,.57*s),brass,false,m)
			end
			m.WorldPivot=C(origin)
			local alpha=(k+.5)/7
			local start=from:Lerp(anchor,alpha)-up*(.43*sin(alpha*pi))
			local aim=CFrame.lookAt(start,anchor+up*.05)*A(0,0,pi/4+k*pi/2)
			links[k+1]={m,aim,dir*(5+alpha*6)+up*rng:NextNumber(3,9),s=if i%2==0 then -1 else 1}
		end
		table.insert(chains,{time=2.48+(i-1)*.68,links=links})
	end
	local sparks={}
	for i=1,84 do
		local a=rng:NextNumber(0,tau)
		local r=rng:NextNumber(2,17)
		local size=rng:NextNumber(.025,.12)
		local p=part("Cinder",V(size,size*rng:NextNumber(1,4),size),C(),if i%4==0 then hot else orange,true)
		sparks[i]={p,radial(a)*r,rng:NextNumber(2.5,6.5),rng:NextNumber(0,18)}
	end

	local function label(name,y,width,height,font,color)
		local x=Instance.new("TextLabel")
		x.Name=name
		x.BackgroundTransparency=1
		x.AnchorPoint=Vector2.new(.5,.5)
		x.Position=UDim2.fromScale(.5,y)
		x.Size=UDim2.fromScale(width,height)
		x.Font=font
		x.TextScaled=true
		x.TextColor3=color
		x.ZIndex=10
		local edge=Instance.new("UIStroke")
		edge.Color=RGB(27,7,19)
		edge.Thickness=2.5
		edge.Parent=x
		x.Parent=stage.screen
		return x,edge
	end
	local title,outline=label("InfernalName",.799,.87,.115,Enum.Font.LuckiestGuy,Color3.new(1,1,1))
	title.Text="MALGRATH"
	local fade=Instance.new("UIGradient")
	fade.Color=ColorSequence.new({
		ColorSequenceKeypoint.new(0,RGB(255,251,210)),
		ColorSequenceKeypoint.new(.42,hot),
		ColorSequenceKeypoint.new(.87,RGB(255,66,26)),
		ColorSequenceKeypoint.new(1,RGB(157,28,34))
	})
	fade.Rotation=90
	fade.Parent=title
	local sub,subedge=label("Epithet",.868,.62,.036,Enum.Font.GothamBlack,RGB(255,223,183))
	sub.Text="◆   LORD OF THE ABYSS   ◆"
	local function pose(name,x,y,z)
		local m=stage.joints[name]
		if m then m.Transform=A(x,y or 0,z or 0) end
	end
	local eyes={}
	for _,p in model:GetDescendants() do
		if p:IsA("BasePart") and (p.Name=="eyeL" or p.Name=="eyeR") then
			p.Material=Enum.Material.Neon
			table.insert(eyes,p)
		end
	end
	local function actor(t)
		if t<burst then return end
		if model.Parent~=world then model.Parent=world end
		local lift=ease(t,burst,8.5)
		local drop=ease(t,8.58,9.42)
		local coil=ease(t,9.46,10.33)*(1-ease(t,10.33,10.65))
		local lunge=ease(t,10.29,10.73)*(1-ease(t,11.08,11.95))
		local cry=ease(t,roar-.15,roar+.18)*(1-ease(t,11.46,12.8))
		local wave=sin(t*2.8)
		local tremor=cry*sin(42*t)
		local push=hit(t,9.42,6)
		local flex=.48*coil+.56*push+.7*(1-lift)
		pose("Body",-.15*flex+.045*cry+.018*wave,.055*sin(t*1.7),.02*wave)
		pose("Neck",-.22*coil+.09*cry+.02*wave)
		pose("Neck2",-.08*flex+.08*cry,.055*wave)
		pose("Head",-.1*coil+.065*cry+.019*tremor,-.11+.08*wave,.035*wave)
		pose("Jaw",.265-.71*cry+.016*tremor-.045*wave)
		for i=1,3 do pose("Tail"..i,.04*wave,.16*sin(2*t-i)) end
		for _,s in {"L","R"} do
			local sign=if s=="L" then -1 else 1
			pose("LegUpper"..s,-.48*flex,.04*sign)
			pose("LegLower"..s,.78*flex)
			pose("Foot"..s,-.28*flex)
			pose("ArmUpper"..s,.31*cry-.34*flex,0,sign*.28*cry)
			pose("Wing"..s,-.12*cry,sign*.05,sign*(.62*(1-lift)-.33*cry+.18*coil+.094*wave))
			pose("WingTip"..s,0,0,sign*(.42*(1-lift)-.19*cry+.13*sin(t*2.8-.65)))
		end
		for _,p in eyes do p.Color=orange:Lerp(hot,cry) end
		local y=-8.45+11.75*lift-3.26*drop-.31*flex+.19*lunge
		model.PrimaryPart.CFrame=C(origin+V(0,y,-2.75*lunge))*A(0,.09*sin(t*1.1),0)
	end
	local grade,bloom=stage.grade,stage.bloom
	bloom.Intensity=.20
	bloom.Threshold=1.06
	bloom.Size=33
	local function draw(t)
		local charge=ease(t,1,6.43)
		local heat=ease(t,4.5,6.46)
		local shock=hit(t,burst,4.1)
		local impact=hit(t,9.42,6)
		local roarHit=hit(t,roar,4.25)
		local dim=ease(t,6.38,6.65)*(1-ease(t,6.75,6.83))
		local shake=.018*charge*(1-ease(t,6.25,6.5))+.35*shock+.29*impact+.21*roarHit
		local snap=0
		for _,ch in chains do
			local age=t-ch.time
			snap+=hit(t,ch.time,8)
			if age<1.75 then
				for i,k in ch.links do
					if age<=0 then
						k[1]:PivotTo(k[2]+origin)
					else
						local u=age*(1+.035*i)
						k[1]:PivotTo(k[2]*A(u*6,u*k.s*4,0)+origin+k[3]*u-up*(17*u*u))
					end
				end
			elseif ch.links[1][1].Parent then
				for _,k in ch.links do k[1]:Destroy() end
			end
		end
		shake+=.13*snap
		local wobble=.025+heat*.125
		local eggCF=C(center+up*(.12*sin(2*t)+2.32*heat))*A(wobble*sin(22*t),.12*sin(t)+heat*3.14,wobble*cos(29*t))
		if t<burst then
			egg:PivotTo(eggCF+origin)
			for _,p in core do p.Color=scarlet:Lerp(hot,math.min(1,charge*.8+.18*sin(8*t)+.26)) end
			heart.Brightness=2+charge*4+snap*6
		elseif t<burst+2.42 then
			for _,p in core do p.Transparency=1 end
			heart.Brightness=0
			local u=t-burst
			local at=C(center+up*2.32)*A(0,pi,0)
			for _,k in shards do
				local p=k[1]
				p.CFrame=at*k[2]*A(u*k[4],3*u,0)+origin+V(-k[3].X,k[3].Y,-k[3].Z)*u-up*(13*u*u)
				p.Transparency=ease(u,.79,1.87)
			end
		elseif egg.Parent then egg:Destroy() end
		for _,k in stones do
			local lift=ease(t,4.35,6.72)*(1-ease(t,6.82,8.6))
			local h=lift*(1.2+.72*sin(k[3]*3+t))
			k[1].CFrame=k[2]*C(0,h,2*lift)*A(h*.31,0,h*.13)+origin
		end
		for i,m in rings do
			local dt=t-({burst,9.42,roar})[i]
			if dt>=0 and dt<.86 then
				local radius=.25+dt*(if i==3 then 2.8 else 2.1)
				m:ScaleTo(radius)
				m:PivotTo(C(origin+up*(.26+dt*(if i==3 then 5 else 1.5))))
			elseif dt<0 then
				if not m:GetAttribute("Hidden") then m:PivotTo(C(origin-up*30)) m:SetAttribute("Hidden",true) end
			elseif m.Parent then m:Destroy() end
		end
		for _,k in sparks do
			local h=(t*k[3]+k[4]+13*ease(t,burst,7.45)+8*ease(t,roar,11.2))%21
			local p=k[1]
			p.CFrame=C(origin+k[2]+V(.4*sin(h),h-1,.48*cos(h)))*A(h,.2*t,h*.6)
			p.Transparency=.1+.9*ease(h,13,20)
		end
		fire.Brightness=1.6+5*shock+3*heat+4*roarHit+sin(7*t)*.58
		lava.Color=scarlet:Lerp(hot,math.min(1,shock+impact+.7*roarHit))
		actor(t)
		-- A push through the nave, crane above the egg, reverse dolly on the breach.
		local yaw,dist,high,target,roll,fov
		if t<4.82 then
			local q=ease(t,-.55,3.32)
			yaw=-.47+.91*ease(t,-.33,5.5)
			dist=22.5-11*q+.51*sin(t*2)
			high=6.9-7.92*q
			target=center
			roll=.086*cos(t*1.46)
			fov=43
		elseif t<burst then
			local q=ease(t,4.82,6.55)
			yaw=.44+2.5*q
			dist=11.2-6.4*q
			high=1+14.7*q
			target=center+up*(heat*2.32)
			roll=.07-.23*q
			fov=46-9*q
		else
			local pull=ease(t,burst,8.75)
			local close=ease(t,9.42,10.29)*(1-ease(t,10.37,11.7))
			local hero=ease(t,10.6,13.8)
			yaw=-.47+.87*pull+.47*hero
			dist=17.4+3.8*pull-6.4*close-1.85*hero
			high=-.68-1.26*pull+2.7*hero
			target=V(0,3.27+3.8*pull-2.9*ease(t,8.54,9.48)+close*.82-.53*hero,-4.4*close-1.45*hero)
			roll=.09*(1-pull)-.058*close
			fov=41-4*close+8*roarHit-2*hero
		end
		local aspect=camera.ViewportSize.X/math.max(camera.ViewportSize.Y,1)
		local fit=math.max(1,(if t>=burst then .99 else .79)/math.max(.35,aspect))
		local delta=V(sin(yaw)*dist,high,-cos(yaw)*dist)
		local eye=target+delta*fit+V(sin(49*t),cos(36*t),0)*shake
		camera.CFrame=CFrame.lookAt(origin+eye,origin+target)*A(0,0,roll)
		camera.FieldOfView=fov
		local back=V(-sin(yaw),0,cos(yaw))
		moon:PivotTo(C(origin+back*35+up*(11+3*ease(t,burst,9)))*A(0,-yaw,.08*t))
		veil.Color=RGB(26,5,21):Lerp(RGB(255,106,24),math.min(1,shock+roarHit*.7))
		grade.Brightness=.42*shock+.14*impact+.18*roarHit+.05*snap-.86*dim
		grade.Contrast=.045+.09*charge
		grade.Saturation=-.04
		grade.TintColor=RGB(255,241,237)
		local show=ease(t,11.81,12.18)
		title.Size=UDim2.fromScale(.87,.115+.058*(1-show))
		title.TextTransparency=1-show
		outline.Transparency=1-show
		sub.TextTransparency=1-ease(t,12.14,12.57)
		subedge.Transparency=sub.TextTransparency
	end
	return draw
end

return {
	duration=15.4,
	build=build,
	cues={
		{0,"mythicRumble",.65,.63,5.45},
		{.34,"epicThunder",.46,.61,2.6},
		{1.58,"whoosh",.52,.66,1.1},
		{2.48,"eggCrack",.86,.69,.67},
		{3.16,"eggCrack",.84,.79,.62},
		{3.84,"eggCrack",.95,.9,.6},
		{4.52,"eggCrack",1.1,1.12,.8},
		{4.54,"mythicImpact",.71,.84,.94},
		{4.81,"secretRise",.78,.68,1.84},
		{5.44,"specialWindup",.68,.84,1.04},
		{burst,"eggHatch",.91,.61,1.36},
		{burst,"mythicImpact",1.05,.71,2.08},
		{burst+.12,"epicThunder",.48,.66,2.44},
		{8.46,"whoosh",.53,.64,1.09},
		{9.42,"eggImpact",.95,.68,1.4},
		{9.74,"mythicRumble",.54,.77,3.1},
		{roar-.08,"legendaryRoar",1.14,.81,3.44},
		{roar,"mythicImpact",.61,.91,1.36},
		{roar+.24,"legendaryRoar",.44,.58,2.69},
		{11.87,"super",.53,.58,2.94},
	},
}
