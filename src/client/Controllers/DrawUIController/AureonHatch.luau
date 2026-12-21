--!nonstrict
-- Dawn at the suspended observatory. The sun is trapped inside an orrery.
-- Only the reveal driver owns time, audio, camera restoration and instance disposal.
local battle = script.Parent.Parent.BattleUIController
local Rays = require(battle.GodlyRays)
local Sun = require(battle.AureonFx)
local V, C, A, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local sin, cos, pi, exp = math.sin, math.cos, math.pi, math.exp
local tau = 2 * pi
local gold, pearl, white = rgb(255,171,38), rgb(255,243,196), rgb(255,253,244)
local aqua, cobalt, night = rgb(74,232,255), rgb(30,111,188), rgb(15,25,74)
local stone, rim = rgb(140,178,218), rgb(82,111,167)
local neon, smooth, foil = Enum.Material.Neon, Enum.Material.SmoothPlastic, Enum.Material.Metal
local SPLIT, LAND = 6.42, 9.65
local function sat(x) return math.clamp(x,0,1) end
local function ease(x,a,b)
	local k=sat((x-a)/(b-a))
	return k*k*(3-2*k)
end
local function pulse(t,peak,width) return exp(-((t-peak)/width)^2) end
local function polar(q) return X*cos(q)+Z*sin(q) end

local function title(screen)
	local foot=Instance.new("Frame")
	foot.Name="Crown"
	foot.Size=UDim2.fromScale(1,.36)
	foot.Position=UDim2.fromScale(0,.64)
	foot.BorderSizePixel=0
	foot.BackgroundColor3=rgb(9,13,47)
	foot.ZIndex=12
	foot.Parent=screen
	local grad=Instance.new("UIGradient")
	grad.Rotation=90
	grad.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.65,.25),NumberSequenceKeypoint.new(1,.12)})
	grad.Parent=foot
	local function label(name,sz,at,font,col)
		local l=Instance.new("TextLabel")
		l.Text=name
		l.TextScaled=true
		l.Font=font
		l.Size=sz
		l.Position=at
		l.AnchorPoint=Vector2.new(.5,.5)
		l.TextColor3=col
		l.BackgroundTransparency=1
		l.ZIndex=14
		l.Parent=foot
		local outline=Instance.new("UIStroke")
		outline.Color=rgb(25,21,57)
		outline.Thickness=if name=="AUREON" then 3 else 1.5
		outline.Parent=l
		return l,outline
	end
	local name,stroke=label("AUREON",UDim2.fromScale(.68,.33),UDim2.fromScale(.5,.54),Enum.Font.GothamBlack,white)
	local shade=Instance.new("UIGradient")
	shade.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,white),ColorSequenceKeypoint.new(.45,pearl),ColorSequenceKeypoint.new(1,gold)})
	shade.Rotation=90
	shade.Parent=name
	local sub,edge=label("G O D L Y    •    GUARDIAN OF THE SKY",UDim2.fromScale(.6,.094),UDim2.fromScale(.5,.787),Enum.Font.GothamBold,aqua)
	return function(t)
		local k=ease(t,11.56,12.13)
		local h=ease(t,11.95,12.49)
		foot.Visible=k>0
		foot.Position=UDim2.fromScale(0,.64+.055*(1-k))
		foot.BackgroundTransparency=1-k
		name.TextTransparency=1-k
		stroke.Transparency=1-k
		sub.TextTransparency=1-h
		edge.Transparency=1-h
	end
end

local function build(stage)
	local world,origin,camera=stage.world,stage.origin,stage.camera
	local hero=stage.model
	local random=Random.new(90513)
	local function rnd(a,b) return random:NextNumber(a,b) end
	local foreground={}
	local function part(label,sz,cf,color,material,shape)
		local p=Instance.new("Part")
		p.Name=label
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.CastShadow=false
		p.Material=material or smooth
		p.Size=sz
		p.CFrame=cf+origin
		p.Color=color
		if shape then p.Shape=shape end
		p.Parent=world
		if cf.Z>16 and cf.Z<36 and math.abs(cf.X)>4 and math.abs(cf.X)<9 then table.insert(foreground,p) end
		return p
	end
	local function disk(r,h,top,color,material)
		return part("Dais",V(h,r*2,r*2),C(0,top-h/2,0)*A(0,0,pi/2),color,material,Enum.PartType.Cylinder)
	end
	local low=camera.ViewportSize.Y<600 or camera.ViewportSize.X<600
	local f=Rays.new(world,C(origin),1,low)
	local showTitle=title(stage.screen)
	stage.bloom.Size=34
	stage.bloom.Intensity=.43
	stage.bloom.Threshold=1.05

	-- The walls meet below the cloud line. A stepped causeway points to the occluded sun.
	local dawn=rgb(35,85,151)
	local sky={}
	for _,yaw in {0,pi/2,-pi/2,pi} do
		table.insert(sky,part("Firmament",V(261,310,1),A(0,yaw,0)*C(0,25,-130),night,neon))
	end
	part("Sea",V(310,1,310),C(0,-34,0),rim)
	local solar=V(0,19,-64)
	local sun=part("Sun",V(1,55,55),C(solar)*A(0,pi/2,0),pearl,neon,Enum.PartType.Cylinder)
	local moon=part("Eclipse",V(1,53,53),C(solar+Z*1.1)*A(0,pi/2,0),night,neon,Enum.PartType.Cylinder)
	for i=1,(low and 45 or 94) do
		local r=rnd(.09,.43)
		part("Star",V(r,r,.09),C(rnd(-118,118),rnd(0,92),-110)*A(0,0,.785),if i%4==0 then aqua else white,neon)
	end
	for i=1,(low and 25 or 48) do
		local x=polar(i*2.4)*rnd(33,96)
		local y=rnd(-20,-10)
		local r=rnd(7,20)
		part("Cloud",V(r*2,r,r*1.4),C(x+Y*y)*A(0,i,0),stone:Lerp(white,rnd(.04,.92)),smooth,Enum.PartType.Ball)
	end
	-- Layer the horizon below the temple with banks of cloud.
	for i=1,22 do
		local v=polar(i*tau/22)*77-Y*27
		for j=-1,1 do
			local w=if j==0 then 36 else 29
			local pos=v+polar(i*tau/22+pi/2)*j*10+Y*(4*cos(i*5.7)-math.abs(j)*5)
			part("CloudBank",V(w,w,w),C(pos),stone:Lerp(white,.24+.08*j),smooth,Enum.PartType.Ball)
		end
	end
	disk(10.3,4,-.7,night)
	disk(10.4,.3,-.4,gold,foil)
	disk(10,.27,-.13,rim)
	disk(9.5,.13,0,stone)
	disk(7,.12,.02,gold,foil)
	disk(6.85,.11,.035,rim)
	disk(5.35,.12,.06,stone)
	for i=1,10 do
		local q=i*tau/10
		local p=polar(q)*8.24
		part("Inlay",V(.78,.08,.78),C(p)*A(0,pi/4-q,0),pearl,neon)
	end
	for i=1,16 do
		local pos=V(0,-.18-i*.12,9.8+i*1.84)
		part("Path",V(5.75,.42,1.78),C(pos),stone)
		part("Step",V(5.78,.085,.13),C(pos+V(0,.205,.76)),gold,neon)
	end
	for _,side in {-1,1} do
		for i=1,6 do
			local p=V(side*(if i<=3 then 6.7 else 12+(i-4)*5),0,if i<=3 then 12+i*7 else -12-(i-4)*11)
			local h=if i<=3 then 10-i*1.3 else (i-3)*4+6
			local c=C(p)*A(0,-side*pi*.125,0)
			part("Column",V(2.25,h+19,2.25),c*C(0,(h-19)*.5,0),stone)
			part("Capital",V(3,.66,3),c*C(0,h,0),pearl)
			part("Crown",V(2.88,.23,2.88),c*C(0,h+.4,0),gold,foil)
			part("Pinnacle",V(1.35,1.35,1.35),c*C(0,h+2,0)*A(0,pi/4,pi/4),aqua,neon)
			part("Inlay",V(.14,h+4,.15),c*C(0,h/2-2,1.13),pearl,neon)
		end
	end
	-- An egg assembled from individual enamel scales. Adjacent rows overlap until the seams ignite.
	local shell={}
	local function tile(p,frame)
		table.insert(shell,{p,frame,rnd(0,tau),rnd(.6,1.4)})
	end
	local rings={{-3,0},{-2.73,1.16},{-1.94,2.01},{-1,2.37},{.1,2.45},{1.11,2.16},{2.1,1.7},{2.86,.96},{3.24,0}}
	local n=12
	for j=1,#rings-1 do
		local y,r=unpack(rings[j])
		local y2,r2=unpack(rings[j+1])
		local length=math.sqrt((y2-y)^2+(r2-r)^2)
		local width=math.max(r,r2)*2*math.tan(pi/n)
		for i=1,n do
			local color=if j==4 or j==8 or j==1 then gold elseif j==2 or j==7 then pearl elseif i%3==0 then rgb(176,225,255) else white
			local cf=A(0,i*tau/n,0)*C(0,(y+y2)/2,(r+r2)/2)*A(math.atan2(r2-r,y2-y),0,0)
			tile(part("Porcelain",V(width,.038+length,.16),cf,color,if color==gold then foil else smooth),cf)
			if j==4 then
				local gem=cf*C(0,0,.12)*A(0,0,pi/4)
				tile(part("Gem",V(.51,.51,.15),gem,aqua,neon),gem)
			end
		end
	end
	local core=part("Heart",V(4.8,5.98,4.8),C(0,5,0),gold,neon,Enum.PartType.Ball)
	local motes={}
	for i=1,(low and 19 or 37) do
		local k=rnd(.6,1.3)
		local p=part("Feather",V(.23,.075,.99)*k,C(),if i%4==0 then gold else pearl,if i%3==0 then neon else smooth)
		table.insert(motes,{p,rnd(0,tau),rnd(5,16),rnd(0,1),k})
	end
	local key=Instance.new("PointLight")
	key.Color=pearl
	key.Range=32
	key.Parent=core
	local _,size=hero:GetBoundingBox()
	hero:ScaleTo(hero:GetScale()*math.min(8.65/size.Y,13.8/size.Z))
	local box,scaled=hero:GetBoundingBox()
	local offset=V(-box.X,scaled.Y/2-box.Y,-box.Z)
	local function bend(name,x,y,z)
		local m=stage.joints[name]
		if m then m.Transform=A(x,y or 0,z or 0) end
	end
	local function animate(t,foot)
		if t<SPLIT then return end
		local wing=ease(t,6.53,7.36)
		local flight=1-ease(t,9.42,10.03)
		local cry=ease(t,10.18,10.67)*(1-ease(t,11.23,12.34))
		local bow=pulse(t,9.77,.24)
		local lift=1-ease(t,6.42,7.65)
		local breath=sin(t*2.26)
		local dip=1.22*bow
		local yaw=pi-.08-.48*ease(t,9.75,12.59)
		hero:PivotTo(C(origin+Y*(foot+.13))*A(0,yaw,0)*C(offset))
		if not hero.Parent then hero.Parent=world end
		bend("Body",.12*lift-.10*bow+.055*cry,.04*breath,.023*flight*sin(4*t))
		bend("Neck",-.12*lift-.17*bow+.16*cry+.029*breath,.062*cos(t*1.84))
		bend("Head",-.09*lift+.055*cry-.12*bow+.024*cos(4*t),-.15*ease(t,11.55,13.64),.02*breath)
		bend("Jaw",.22-.59*cry+.016*breath)
		bend("Tail1",.13*flight,.16*sin(3*t))
		bend("Tail2",.07,.19*sin(3*t-1.4))
		for _,side in {-1,1} do
			local suffix=if side==1 then "R" else "L"
			local flap=.19*flight*sin((t-7.04)*6)+.047*breath
			bend("Wing"..suffix,.17*flight,.18*side*flight,side*(.33-.83*wing+flap+.36*bow+.38*ease(t,10.9,13.8)))
			bend("WingTip"..suffix,-.16*flight,.16*side,side*(.23-.40*wing+.08*breath+flap))
			bend("FrontUpper"..suffix,-.52*flight+.16*dip+.055*side*flight)
			bend("FrontLower"..suffix,.92*flight-.32*dip)
			bend("LegUpper"..suffix,.29*flight+.11*dip)
			bend("LegLower"..suffix,-.48*flight-.2*dip)
		end
	end

	local function shot(t,egg,foot,flare)
		local eye,focus,fov,roll
		if t<4.56 then
			-- Rush down the broken stair, brake hard, skim along the jeweled belt.
			local u=sat(t/4.56)
			local az=-.055+.535*ease(t,1.43,4.95)
			local d=11.1+31*(1-u)^3
			eye=V(d*sin(az),4.5+4.4*(1-u)^2+.56*sin(3*t),d*cos(az))
			focus=egg+Y*(1.65*(1-u))
			fov=48-6*ease(t,0,3)
			roll=-.066*sin(u*tau)
		elseif t<SPLIT then
			-- Look into the spinning astrolabe, then align all three rings at the horizon.
			local k=ease(t,4.56,6.26)
			local az=-1.47*(1-k)
			local d=6+12*k
			eye=V(d*sin(az),22-18.4*k,d*cos(az))
			focus=egg
			fov=53-15*k
			roll=.23*(1-k)
		elseif t<LAND then
			local k=ease(t,SPLIT,9.25)
			local az=.67-1.12*k
			local d=20+6*ease(t,6.8,7.8)-4*ease(t,8.23,9.69)
			eye=V(d*sin(az),foot*.47+3.3,d*cos(az))
			focus=Y*(foot+4.05)
			fov=47-9*ease(t,7.69,9.15)
			roll=.078*sin((t-SPLIT)*1.77)
		else
			local k=ease(t,LAND,13.34)
			local az=-.47+.84*k-.18*ease(t,13.27,15)
			local d=18+5*k-2*ease(t,13,15)
			eye=V(d*sin(az),2.5+4.1*k,d*cos(az))
			focus=Y*(3.77-1.12*ease(t,11.43,12.27))+Z*1.24
			fov=43-6*pulse(t,10.21,.37)+2*k
			roll=-.064*(1-k)
		end
		local jitter=.16*pulse(t,LAND,.27)+.075*flare+.036*pulse(t,10.67,.45)
		eye+=jitter*V(math.noise(t*35,0),math.noise(0,t*34),0)
		local aspect=camera.ViewportSize.X/math.max(1,camera.ViewportSize.Y)
		local need=if t<6.42 then .94 else 1.17
		local widen=math.max(1,need/math.max(.32,aspect))
		local zoom=math.min(widen,1.69)
		eye=focus+(eye-focus)*(widen/zoom)
		camera.FieldOfView=math.deg(2*math.atan(math.tan(math.rad(fov*.5))*zoom))
		camera.CFrame=CFrame.lookAt(origin+eye,origin+focus)*A(0,0,roll)
		camera.Focus=C(origin+focus)
	end

	return function(t)
		local release=ease(t,SPLIT,SPLIT+.78)
		local dawnK=ease(t,6.16,8)
		local load=ease(t,2.13,6.19)
		local flare=pulse(t,SPLIT,.15)+.47*pulse(t,LAND,.15)
		local holy=ease(t,9.94,10.74)
		local egg=Y*(4.37+.21*sin(t*2.65)+1.64*load)
		local lift=ease(t,6.42,7.52)
		local descent=sat((t-8.52)/(LAND-8.52))
		local foot=(1-descent*descent)*(2+6*lift+.22*sin(t*4))
		animate(t,foot)
		shot(t,egg,foot,flare)
		showTitle(t)
		-- Clear the pillars behind the opening dolly before the wide reveal orbit.
		for _,p in foreground do p.Transparency=ease(t,4.1,4.55) end
		stage.grade.Brightness=-.038+.74*flare+.055*holy
		stage.grade.Contrast=.1-.05*dawnK
		stage.grade.Saturation=.03
		stage.grade.TintColor=rgb(198,222,255):Lerp(rgb(255,249,235),dawnK)
		stage.bloom.Intensity=.19+.07*load+.15*flare
		for _,wall in sky do wall.Color=night:Lerp(dawn,dawnK) end
		moon.Transparency=dawnK*(1-.96*ease(t,8.1,9.9))
		moon.Color=night:Lerp(rgb(26,49,101),dawnK)
		moon.Size=V(1,53-4*dawnK,53-4*dawnK)
		sun.Color=gold:Lerp(rgb(255,160,52),dawnK)
		f:begin()
		-- A double corona grows from the sun's limb as its shadow evaporates.
		f:ring(solar+Z*2,X,Y,28.5,.29,white,.8)
		f:ring(solar+Z*2,X,Y,30.2,.2,gold,.75)
		for i=1,32 do
			local q=t*.043+i*tau/32
			local dir=X*cos(q)+Y*sin(q)
			local len=(if i%4==0 then 25 else 7)+4*sin(t*1.8+i)+dawnK*13
			f:ray(solar+dir*27,solar+dir*(27+len),1.29,0,pearl,.54)
		end
		local charge=1-ease(t,6.27,6.58)
		local age=math.max(0,t-SPLIT)
		if t<7.89 then
			local spin=.43*math.min(t,6.42)+2.15*load
			local shake=load*(.04*sin(t*19)+.053*sin(t*10))
			local mount=C(egg)*A(shake,spin,-shake)
			local open=ease(t,5.57,6.43)*.16
			local scatter=1-(1-sat(age/1.4))^3
			local vanish=ease(age,.35,1.27)
			for i,row in shell do
				local p,frame,q,k=unpack(row)
				local dir=frame.Position.Unit
				local drift=dir*(open+scatter*12*k)+Y*(scatter*4-age*age*8)
				p.CFrame=mount*(frame+drift)*A(q*scatter,age*((i%8)-4)*2.2,scatter*q)+origin
				p.Transparency=vanish
			end
			local r=2.22+.16*load
			core.Size=V(2*r,6+.46*load,2*r)
			core.CFrame=C(egg+origin)
			core.Transparency=1-charge
			key.Brightness=.32+load*1.6+flare*3.2
			if charge>.01 then
				for i=1,3 do
					local align=ease(t,4.53,6.23)
					local a=A((sin(t*1.37+i*2.2)*.89+1.19)*(1-align),i*2.07+t*.53*(1-align),0)
					local u,v=a.RightVector,a.ZVector
					local radius=3.5+.54*i+.4*sin(t+i)+align*(i*.58)
					local alpha=charge*ease(t,.12*i,1.1)
					f:ring(egg,u,v,radius,.055,if i==2 then aqua else gold,alpha)
					local theta=t*(1+.16*i)+i*1.87+load*5
					f:arc(egg,u,v,radius,theta-1.14,1.14,0,.13,white,alpha)
					f:star(egg+(u*cos(theta)+v*sin(theta))*radius,u,.43,pearl,alpha)
				end
				for i=1,6 do
					local q=t*1.7+i*tau/6
					local a=polar(q)
					local p=egg+a*6.7-Y*(3+sin(i+t))
					f:ray(p,egg+a*2.35,0,.14,aqua,load*charge,a*1.8+Y*3,-a*2-Y*2)
				end
			end
		else
			if #shell>0 then
				for _,row in shell do row[1].Transparency=1 end
				table.clear(shell)
				core.Transparency=1
			end
			key.Brightness=1.04
			core.CFrame=C(origin+V(5,9,9))
		end
		Sun.seal(f,Y*.106,X,Z,6.24+.21*sin(2*t),t*.75,.52+.31*load,false)
		local beam=ease(t,5.97,6.4)*(1-ease(t,6.59,7.64))
		if beam>.01 then
			f:ray(Y*.1,Y*68,8*beam,1.7,pearl,beam)
			f:ray(Y*.1,Y*68,3.7*beam,1,white,beam)
		end
		f:burst(egg,sat(age/1.36),23,white,aqua,26)
		-- Phoenix-like wing trails split out behind the living feathers.
		local crown=ease(t,6.52,7.55)
		local center=Y*(foot+4.99)-Z*5
		local radius=8.4*crown+1.38*holy
		Sun.seal(f,center,X,Y,radius,t*.72,.86*crown,true)
		local wings=crown*(1-ease(t,8.25,9.47))+.78*ease(t,9.76,10.64)*(1-ease(t,11.24,12.3))
		if wings>.025 then
			for _,side in {-1,1} do
				for i=1,7 do
					local k=i/7
					local p=center+X*side*(1.1+1.6*k)+Z*1.4
					local tip=p+V(side*(6+7*k),10-12*k+sin(4*t-k*2),-1)*wings
					local curve=X*side*5+Y*(2+3*k)
					f:ray(p,tip,.92*wings,0,aqua,.71*wings,curve,-Y*2)
					f:ray(p,tip,.37*wings,0,pearl,wings,curve,-Y*2)
				end
			end
		end
		for i=0,2 do
			local k=sat((t-LAND-i*.16)/1.35)
			if k>0 and k<1 then
				f:ring(Y*(.15+i*.4),X,Z,2+22*(1-(1-k)^3),.48*(1-k),if i==1 then aqua else pearl,1-k)
			end
		end
		f:burst(Y*.16,sat((t-LAND)/1.49),21,pearl,gold,37)
		for i,row in motes do
			local p,q,r,h,k=unpack(row)
			local u=(h+t*.156)%1
			local a=q+t*.39
			local spread=1-.52*load+1.62*release-.94*dawnK
			local pos=polar(a)*spread*r+Y*(if t<SPLIT then 18*u-2 else 17-20*u)
			p.CFrame=C(origin+pos)*A(.52*sin(q+t*2.3),a+t*k,.71*cos(t*2+i))
			p.Transparency=1-ease(u,0,.16)*(1-ease(u,.71,.99))*.86
		end
		f:finish()
	end
end

return {
	duration=15,
	build=build,
	cues={
		{0,"secretRise",.72,.66,3.6},
		{.14,"legendaryChoir",.43,.78,3.85},
		{.62,"whoosh",.64,.72,1.7},
		{2.22,"super",.57,.87,2},
		{3.38,"eggCrack",.74,.74,.71},
		{4.41,"specialWindup",.8,.65,1.68},
		{4.62,"mythicRumble",.54,.85,1.57},
		{5.47,"eggCrack",.97,.93,.63},
		{SPLIT,"eggHatch",1,.82,1.4},
		{SPLIT,"mythicImpact",.84,.95,1.75},
		{6.54,"legendaryChoir",.92,.83,3.54},
		{7.52,"secretRise",.42,1.21,1.66},
		{8.6,"whoosh",.82,.71,1.19},
		{LAND,"eggImpact",.84,.62,1.67},
		{LAND,"epicThunder",.44,.71,1.68},
		{10.39,"legendaryRoar",1.18,.81,2.7},
		{10.56,"super",.52,1.16,1.66},
		{11.56,"legendaryChoir",.82,1.1,3.34},
	}
}
