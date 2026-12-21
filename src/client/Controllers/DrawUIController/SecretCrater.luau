-- Temporary, non-interactive impact effects on the existing plaza surface.
local Crater = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, tau = math.sin, math.cos, 2*math.pi
local hex = Color3.fromHex
local up = Vector3.yAxis
local function radial(a)
	return V(sin(a),0,cos(a))
end
local function part(parent,cf,size,color,wedge)
	local p = Instance.new(if wedge then "WedgePart" else "Part")
	p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery = true,false,false,false
	p.Material,p.CastShadow = Enum.Material.SmoothPlastic,false
	p.Color,p.Size,p.CFrame = color,size,cf
	p.Transparency=1
	p.Parent = parent
	return p
end

local function ring(parent,origin,n,col)
	local parts = {}
	for i=1,n do
		local segment=part(parent,origin,Vector3.one,col)
		segment.Material=Enum.Material.Neon
		table.insert(parts,segment)
	end
	return function(age,y,radius)
		local q = math.clamp(age/.84,0,1)
		local r = .5+radius*(1-(1-q)^2)
		for i,p in parts do
			if age<0 or q==1 then
				p.Transparency=1
			else
				local a = tau*i/n
				p.Transparency = .06+.94*q*q
				p.Size = V(r*tau/n*1.03,.13,.36*(1-q)+.03)
				p.CFrame = origin*C(radial(a)*r+up*(y+q*.42))*A(0,a,0)
			end
		end
	end
end

local function eject(parent,base,random,count,shell,tile)
	local fragments = {}
	for i=1,count do
		local a = tau*i/count+random:NextNumber(-.22,.22)
		local v = radial(a)
		local spark = i%3==0
		local s = if spark then .072 else random:NextNumber(.1,.68)
		local col = if spark then hex("FFF4B6") elseif shell then hex("FFBF42") else tile:Lerp(hex("482D23"),random:NextNumber(.12,.65))
		local size = if spark then V(.05,.06,.67) else V(s*1.3,s*.76,s*1.7)
		local p=part(parent,base,size,col,shell and not spark)
		if spark then p.Material=Enum.Material.Neon end
		local speed = random:NextNumber(2.5,14)
		local origin = v*(if shell then .9 else 1.5)+up*(if shell then 2 else .25)
		table.insert(fragments,{p,origin,v*speed+up*random:NextNumber(4,19),random:NextNumber(3,11),spark})
	end
	return function(age)
		for _,item in fragments do
			local p,origin,vel,spin,spark=unpack(item)
			local pos = origin+vel*age-up*(13*age*age)
			if age<0 or pos.Y<0 then
				p.Transparency=1
			else
				p.Transparency=math.clamp((age-1.05)*2,0,1)
				p.CFrame = base*(if spark then CFrame.lookAlong(pos,vel-up*(26*age)) else C(pos)*A(age*spin,spin,age*4))
			end
		end
	end
end


local function dust(parent,origin,tile)
	local anchor=part(parent,origin*C(0,.32,0),Vector3.one,tile)
	local puff=Instance.new("ParticleEmitter")
	puff.Texture="rbxasset://textures/particles/smoke_main.dds"
	puff.Enabled=false
	puff.EmissionDirection=Enum.NormalId.Top
	puff.SpreadAngle=Vector2.new(90,90)
	puff.Lifetime=NumberRange.new(.64,1.55)
	puff.Speed=NumberRange.new(6,17)
	puff.Drag=2.4
	puff.Acceleration=V(0,-3,0)
	puff.Rotation=NumberRange.new(-180,180)
	puff.RotSpeed=NumberRange.new(-40,40)
	puff.Color=ColorSequence.new(tile:Lerp(hex("FFE3BB"),.6),tile)
	puff.Size=NumberSequence.new(1.8,6.4)
	puff.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,.6), NumberSequenceKeypoint.new(.25,.8), NumberSequenceKeypoint.new(1,1)})
	puff.Parent=anchor
	return puff
end

-- A pressure front rolls out along the ground. Emit only on the three shock beats.
local function pressureFront(anchor,tile)
	local vents={}
	for i=1,12 do
		local axis=radial(i*tau/12)
		local outlet=Instance.new("Attachment")
		outlet.CFrame=CFrame.lookAlong(axis*2.2,axis+up*.14)
		outlet.Parent=anchor
		local p=Instance.new("ParticleEmitter")
		p.Enabled=false
		p.Texture="rbxasset://textures/particles/smoke_main.dds"
		p.EmissionDirection=Enum.NormalId.Front
		p.SpreadAngle=Vector2.new(18,8)
		p.Size=NumberSequence.new(2,8)
		p.Speed=NumberRange.new(19,35)
		p.Lifetime=NumberRange.new(.42,1.08)
		p.Drag=2.7
		p.Rotation=NumberRange.new(-180,180)
		p.RotSpeed=NumberRange.new(-85,85)
		p.Color=ColorSequence.new(hex("FFDD9A"),tile:Lerp(hex("86616C"),.5))
		p.Transparency=NumberSequence.new({
			NumberSequenceKeypoint.new(0,.32), NumberSequenceKeypoint.new(.36,.68), NumberSequenceKeypoint.new(1,1)})
		p.Parent=outlet
		table.insert(vents,p)
	end
	local embers=Instance.new("ParticleEmitter")
	embers.Texture="rbxasset://textures/particles/fire_main.dds"
	embers.Enabled=false
	embers.LightEmission=1
	embers.LightInfluence=0
	embers.Color=ColorSequence.new(hex("FFF5B3"),hex("FF4505"))
	embers.EmissionDirection=Enum.NormalId.Top
	embers.SpreadAngle=Vector2.new(77,77)
	embers.Lifetime=NumberRange.new(.42,1.45)
	embers.Speed=NumberRange.new(13,38)
	embers.Acceleration=V(0,-22,0)
	embers.Drag=1.2
	embers.Orientation=Enum.ParticleOrientation.VelocityParallel
	embers.Size=NumberSequence.new(.53,0)
	embers.Squash=NumberSequence.new(-1.1)
	embers.Parent=anchor
	return function(density)
		for _,p in vents do p:Emit(density) end
		embers:Emit(24*density)
	end
end

-- Conduct energy between the cracks in the tiles and the shell. Reuse the same
-- points and branches for every strike, including the last upward discharge.
local function lightning(anchor,random,impact,split)
	local arcs={}
	for i=1,4 do
		local joints,lines={},{}
		for j=1,14 do
			local joint=Instance.new("Attachment")
			joint.Parent=anchor
			joints[j]=joint
			if j==1 then continue end
			local line=Instance.new("Beam")
			line.Attachment0=joints[if j==11 then 6 else j-1]
			line.Attachment1=joint
			line.Enabled=false
			line.FaceCamera=true
			line.Segments=1
			line.LightEmission=.87
			line.LightInfluence=0
			line.Brightness=3
			line.Color=ColorSequence.new(hex("FFF3B1"),hex("67CFFF"))
			line.Parent=anchor
			lines[j]=line
		end
		arcs[i]={points=joints,bolts=lines}
	end
	local lastTick=-1
	return function(t)
		local tick=math.floor((t-impact)*22)
		if tick==lastTick then return end
		lastTick=tick
		local q=math.clamp((t-(split-1.27))/1.27,0,1)
		local charge=math.max(math.exp(-(t-impact)*3.3),q*q)*(1-math.clamp((t-split)*1.87,0,1))
		for i,arc in arcs do
			local active=charge>.045 and random:NextNumber()<.16+.95*charge
			local angle=(i-.25)*tau/4+random:NextNumber(-.42,.42)
			local axis=radial(angle)
			local from=axis*1.18+up*(1.5+1.7*random:NextNumber())
			local to=axis*random:NextNumber(4.4,7.5)-up*.18
			if t>=split then
				from=axis*(2+(t-split)*6)+up*1.4
				to+=up*random:NextNumber(7,13)
			end
			for j,point in arc.points do
				local line=arc.bolts[j]
				if line then line.Enabled=active end
				if not active then continue end
				local u=if j>10 then (j-10)/4 else (j-1)/9
				local rough=sin(u*math.pi)
				local delta=V(random:NextNumber(-.4,.4),random:NextNumber(-.64,.64),random:NextNumber(-.4,.4))
				local pos=if j>10 then arc.points[6].Position:Lerp(to+axis:Cross(up)*1.7,u) else from:Lerp(to,u)
				point.Position=pos+rough*(delta+up*(if j>10 then -.25 else .8))
				if line then
					local width=(if j>10 then .025 else .073)*(.48+charge)
					line.Width0=width*(1-.75*u)
					line.Width1=width*(.94-.79*u)
				end
			end
		end
	end
end

function Crater.new(parent,base,tile,random,impact,split,roar,marine)
	local wave=ring(parent,base,48,hex("FFDA8A"))
	local after=ring(parent,base,36,hex("FF7546"))
	local rocks=eject(parent,base,random,50,false,tile)
	local chips=eject(parent,base,random,34,true,tile)
	local puff=dust(parent,base,tile)
	local blast=pressureFront(puff.Parent,tile)
	-- Backlight lifts the outline away from the park as the shell opens.
	local rim=part(parent,base*C(0,3,3.6),V(7,.5,4),tile)
	local light=Instance.new("PointLight")
	light.Color=if marine then hex("64CAFF") else hex("FFB244")
	light.Range,light.Brightness,light.Parent=12,0,rim
	local cinders=Instance.new("ParticleEmitter")
	cinders.Texture="rbxasset://textures/particles/sparkles_main.dds"
	cinders.Color=ColorSequence.new(hex("FFF8D4"),light.Color)
	cinders.Enabled=false
	cinders.Rate=52
	cinders.Speed=NumberRange.new(1.7,5)
	cinders.Size=NumberSequence.new(.28,0)
	cinders.SpreadAngle=Vector2.new(35,35)
	cinders.Rotation=NumberRange.new(0,180)
	cinders.Lifetime=NumberRange.new(.75,1.95)
	cinders.LightEmission,cinders.LightInfluence=1,0
	cinders.Parent=rim
	local discharge=lightning(puff.Parent,random,impact,split)
	-- Broken slabs carry the colour of the player's plaza. No edits to the real floor.
	local rubble={}
	for i=1,29 do
		local a=i*tau/29
		local r=random:NextNumber(2.3,3.85)
		local cf=base*C(radial(a)*r)*A(-.37,a,random:NextNumber(-.34,.34))
		local tint=tile:Lerp(hex("563629"),random:NextNumber(.22,.58))
		local p=part(parent,cf,V(random:NextNumber(.56,1.1),random:NextNumber(.32,.74),1.1),tint,i%3==0)
		table.insert(rubble,{p,cf})
	end
	local seams={}
	for i=1,10 do
		local a=tau*i/10
		local pt=radial(a)*1.2
		for j=1,4 do
			local b=a+random:NextNumber(-.57,.57)
			local length=random:NextNumber(.76,1.56)
			local delta=radial(b)*length
			local cf=base*C(pt+delta*.5+up*.046)*A(0,b,0)
			local width=.21-j*.034
			local line=part(parent,cf,V(width,.036,length+.055),hex("FF8834"))
			line.Material=Enum.Material.Neon
			table.insert(seams,line)
			pt+=delta
		end
	end
	local last=0
	return function(t)
		local age=t-impact
		if age<0 then return end
		if last<split+.7 then discharge(t) end
		local opening=math.clamp((t-split+1.16)*.87,0,1)
		local release=math.clamp((t-split)*1.25,0,1)
		local power=math.exp(-math.abs(t-split)*2.6)+.6*math.exp(-math.abs(t-roar)*3)
		light.Brightness=.9*opening+power*4.5
		cinders.Enabled=t>split-.85 and t<roar+1.2
		if last<impact then
			puff:Emit(42)
			blast(6)
		end
		if last<split and t>=split then
			if marine then puff.Color=ColorSequence.new(hex("B0EEFF"),hex("439CFC")) end
			puff:Emit(22)
			blast(4)
		end
		if last<roar and t>=roar then
			puff:Emit(12)
			blast(2)
		end
		local q=if t>=roar then t-roar elseif t>=split then t-split else age
		wave(q,.22,22)
		after(q-.094,.19,15)
		if last-impact<1.8 then rocks(age) end
		if t>=split and last-split<1.8 then chips(t-split) end
		if last-impact<.58 or (opening>0 and last<split+.83) then
			for i,v in rubble do
				local lift=if i%3==0 then (1+.4*sin(i+7*t))*opening^2*(1-release^2) else 0
				v[1].Transparency=0
				v[1].CFrame=v[2]*A(lift,i*lift*.18,0)+up*(lift+.55*math.exp(-age*7)*sin(age*12))
			end
		end
		for i,line in seams do
			local delay=((i-1)%4)*.043
			local surge=math.max(0,1-math.abs(t-split+.18+delay)*2)
			line.Transparency=if age<delay then 1 else .08+.66*math.clamp((q-delay)*1.6,0,1)*(1-surge)
		end
		last=t
	end
end

return Crater
