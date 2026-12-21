--!nonstrict
-- Only the effect geometry is temporary. Local points are scaled from the
-- attacking dinosaur's battle slot and projected onto this arena's floor.
local Rays=require(script.Parent.GodlyRays)
local Sun=require(script.Parent.AureonFx)
local V,CF,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local sin,cos,pi=math.sin,math.cos,math.pi
local tau=2*pi
local white,gold,cyan=RGB(255,251,228),RGB(255,157,22),RGB(67,230,255)
local red,amber,ink=RGB(255,12,29),RGB(255,107,14),RGB(5,1,11)
local Stage={}
local function sat(t) return math.clamp(t,0,1) end
local function rise(t,start,stop)
	local x=sat((t-start)/(stop-start))
	return x*x*(3-2*x)
end

local function light(parent,frame,color)
	local at=Instance.new("Attachment")
	at.Parent=parent
	local p=Instance.new("PointLight")
	p.Color=color
	p.Range=46
	p.Brightness=0
	p.Parent=at
	return function(point,power)
		at.Position=point*frame.scale
		p.Brightness=power
	end
end

-- The finisher is a single descending lance framed by two orbiting seals.
local function verdict(s,t,power,cast,focus)
	local f=s.rays
	local lift=s.lift
	local open=rise(t,5.3,7.5)
	local peak=rise(t,9.54,10.46)
	local fade=1-rise(t,12.3,13.18)
	local center=V(-13,26+lift,-14)
	local across=V(.79,0,-.61)
	local iris=V(.61,0,.79)
	local glow=power*fade
	Sun.seal(f,center,across,Y,7+open*27,t*.62,glow,true)
	if glow>.02 then
		for i=1,12 do
			local q=i*tau/12+t*.14
			local vector=across*cos(q)+Y*sin(q)
			local len=(i%3==0 and 25 or 11)+sin(t*3+i)*2
			local start=center+vector*(34+2*sin(q*4))
			f:ray(start,start+vector*len*peak,1.38,0,gold,glow*peak)
		end
		Sun.wings(f,s.actor,t,rise(t,5.2,7.82),glow)
		local crest=f:at(s.actor.model.Head.Position)+Y*12+X*6
		f:star(crest,across,7*cast*(1-rise(t,11.54,12.25)),white,glow*.87)
	end

end

-- A black sun over the arena breaks into three crossing claw marks.
local function eclipse(s,t,power,cast,focus)
	local f=s.rays
	local open=rise(t,5.53,7.6)
	local launch=rise(t,11.32,12.4)
	local plane=V(.8,0,-.6)
	local birth=V(-15,32+s.lift,-17)
	local center=birth:Lerp(focus,launch)+Y*sin(launch*pi)*23
	local crush=rise(t,12.19,12.52)
	local radius=math.max(.05,(7+open*20+1.4*sin(t*4)-launch*11)*(1-crush))
	local a=power*(1-crush)
	local orb=s.eclipse
	orb.Transparency=1-a
	orb.Size=Vector3.one*radius*2*f.scale
	orb.Position=f:world(center)
	if a>.01 then
		f:ring(center,plane,Y,radius*1.13,2,red,a)
		f:ring(center,plane,Y,radius*1.19,.42,amber,a)
		for i=1,6 do
			local q=i*pi/3-t*.77
			local k=plane*cos(q)+Y*sin(q)
			local twist=Y*cos(q)-plane*sin(q)
			f:ray(center+k*radius,center+twist*radius*1.7+k*radius*.88,3.6,0,red,a,twist*12,twist*16-k*13)
			f:arc(center,plane,Y,radius*(1.34+i*.027),q,.93,1.15,0,amber,a)
		end
		for i=1,3 do
			local q=i*2+t*1.13
			local v=V(cos(q),0,sin(q))
			f:arc(center,v,Y,radius*(1+i*.18),t*1.77+i,pi*1.6,0,.92,red,a*cast)
		end
	end
end

function Stage.build(s)
	local actor,target=s.actor,s.target
	local f=Rays.forActor(s.stage,actor,s.arena.lowQuality)
	s.rays=f
	s.ground=f:at(target.basePivot.Position)
	s.height=math.clamp(target.size.Y/f.scale,3,69)
	s.radius=math.clamp(target.size.Z*.34/f.scale,10,25)
	s.focus=s.ground+Y*s.height*.49
	s.trainerPivot=s.actor.basePivot.Rotation*A(0,math.pi/2,0)+f:world(V(-11,0,23))
	if not s.angel then
		local orb=Instance.new("Part")
		orb.Name="Eclipse"
		orb.Transparency=1
		orb.Shape=Enum.PartType.Ball
		orb.Anchored=true
		orb.CanQuery=false
		orb.CanTouch=false
		orb.CanCollide=false
		orb.CastShadow=false
		orb.Material=Enum.Material.Neon
		orb.Color=ink
		orb.Parent=s.stage
		s.eclipse=orb
	end
	local key=light(f.anchor,f,s.main)
	local edge=light(f.anchor,f,s.second)
	local front=light(f.anchor,f,white)
	local main,second=s.main,s.second
	local count=f.low and 16 or 40
	return function(t,power,cast)
		f:begin()
		key(s.focus+Y*9,1.1*rise(t,11.5,12.36))
		edge(V(25,27+s.lift,17),(.32+.46*sat(2.5-game.Lighting.Brightness))*power)
		local dim=sat((2.25-game.Lighting.Brightness)*1.45)
		front(V(-10,5,30),(.28+dim*.53)*(1-rise(t,5,6)))
		for i=1,count do
			local k=i*2.4+t*.14
			local r=15+(i%11)*2
			local pos=V(cos(k)*r, (i*7.3+t*(1.7+i%5)+power*8)%58,sin(k)*r)
			local brightness=.56+.43*sin(i+t*4)
			local color=if i%3==0 then second else main
			if i%5==0 then f:star(pos,X,brightness*.93,color,power)
			else f:ray(pos-Y*(brightness+.16),pos,0,.18,color,power) end
		end
		if s.angel then verdict(s,t,power,cast,s.focus) else eclipse(s,t,power,cast,s.focus) end
		f:finish()
	end
end
return Stage
