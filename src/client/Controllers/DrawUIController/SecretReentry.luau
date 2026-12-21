-- Kármán line → plasma sheath → cloud break. All scene objects belong to the hatch.
-- Only the distant atmosphere tracks the lens. The shell and exhaust fly in world space.
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local px, uv, hex = UDim2.fromOffset, UDim2.fromScale, Color3.fromHex
local sin, cos, clamp, pi = math.sin, math.cos, math.clamp, math.pi
local middle = Vector2.new(.5,.5)
local WHITE, SUN, FIRE, ICE = hex("FFFDF3"),hex("FFCF72"),hex("FF6220"),hex("8EEFFF")
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function ease(t,a,b)
	local x=clamp((t-a)/(b-a),0,1)
	return x*x*(3-2*x)
end

local function part(parent,name)
	local p=Instance.new("Part")
	p.Name=name
	p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=true,false,false,false,false
	p.Size,p.Transparency=Vector3.one,1
	p.Parent=parent
	return p
end

local function rect(parent,z,color,w,h,x,y,alpha)
	local f=Instance.new("Frame")
	f.AnchorPoint,f.BorderSizePixel=middle,0
	f.BackgroundColor3,f.BackgroundTransparency=color,1-(alpha or 1)
	f.ZIndex,f.Size,f.Position=z,px(w,h),px(x,y)
	f.Parent=parent
	return f
end

local function disk(parent,z,color,r,x,y,alpha)
	local f=rect(parent,z,color,r*2,r*2,x,y,alpha)
	Instance.new("UICorner",f).CornerRadius=UDim.new(.5,0)
	return f
end

local function gradient(f,keys,angle)
	local colors={}
	for _,v in ipairs(keys) do table.insert(colors,ColorSequenceKeypoint.new(v[1],hex(v[2]))) end
	local g=Instance.new("UIGradient")
	g.Rotation,g.Color=angle or 90,ColorSequence.new(colors)
	g.Parent=f
end

local function glow(parent,z,color,texture)
	local g=Instance.new("ImageLabel")
	g.AnchorPoint,g.BackgroundTransparency=middle,1
	g.Image=texture or "rbxassetid://123953802071786"
	g.ImageColor3,g.ZIndex,g.Parent=color,z,parent
	return g
end

local function shape(f,w,h,x,y,opacity,angle)
	f.Visible=opacity>.005
	if not f.Visible then return end
	f.Size,f.Position,f.Rotation=px(w,h),px(x,y),angle or 0
	f.ImageTransparency=1-clamp(opacity,0,1)
end

-- The limb is a moving sphere silhouette viewed from hundreds of kilometres away.
-- These sizes are in fixed-height canvas units, independent of device DPI.
local function orbit(parent,rng,root)
	local plate=part(parent,"High atmosphere")
	local surface=Instance.new("SurfaceGui")
	surface.Face=Enum.NormalId.Front
	surface.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize=Vector2.new(1536,864)
	surface.LightInfluence=0
	surface.AlwaysOnTop=false
	surface.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
	surface.Parent=plate
	local sky=rect(surface,1,Color3.new(1,1,1),1536,864,768,432)
	gradient(sky,{{0,"020313"},{.45,"080F2C"},{.78,"183567"},{1,"2A6BC2"}})
	shape(glow(sky,1,hex("31307F")),1640,345,355,257,.55,-26)
	shape(glow(sky,1,hex("164587")),1180,96,355,252,.35,-27)
	local stars=rect(sky,2,WHITE,1536,864,768,432,0)
	for i=1,120 do
		local x,y=rng:NextNumber(-40,1590),rng:NextNumber(-25,780)
		local r=rng:NextNumber(.9,2.65)
		rect(stars,1,i%3==0 and ICE or WHITE,r,r,x,y,rng:NextNumber(.36,.98))
		if i%10==0 then
			shape(glow(stars,1,ICE),28,28,x,y,.66)
			rect(stars,2,WHITE,1,11,x,y,.61)
			rect(stars,2,WHITE,13,1,x,y,.69)
		end
	end
	local limb=rect(sky,3,WHITE,1536,864,768,432,0)
	local r,cx=1920,1040
	local function arc(x)
		return 535+r-math.sqrt(r*r-(x-cx)^2)
	end
	-- Subtle Rayleigh falloff above the ionized edge.
	for j=1,11 do
		local d=135*(j/11)^2
		disk(limb,1,hex("137CEF"),r+d,cx,535+r,.045+.22*(1-j/11)^3)
	end
	local planet=disk(limb,2,Color3.new(1,1,1),r,cx,535+r)
	gradient(planet,{{0,"FFFFFF"},{.0015,"BAFFFA"},{.004,"3BBAFF"},{.012,"116DD4"},
		{.032,"16479B"},{.063,"162E67"},{.11,"061137"},{1,"02051E"}})
	-- Foreshortened cloud banks follow the curvature of the horizon.
	for i=1,62 do
		local x=rng:NextNumber(0,1536)
		local depth=rng:NextNumber(17,448)
		local y=arc(x)+depth
		local tilt=math.deg(math.asin((x-cx)/r))
		shape(glow(limb,3,hex("B9E6FF"),SMOKE),
			rng:NextNumber(110,337),rng:NextNumber(8,23)+depth*.17,x,y,rng:NextNumber(.22,.67),tilt)
	end
	local sx,sy=1125,arc(1125)
	shape(glow(limb,4,hex("FF8835")),740,432,sx,sy,.79)
	shape(glow(limb,4,SUN),321,288,sx,sy,1)
	shape(glow(limb,5,WHITE),1110,51,sx,sy,.98,2)
	shape(glow(limb,5,WHITE),174,178,sx,sy,1)
	disk(limb,6,WHITE,21,sx,sy)
	local air=rect(sky,4,Color3.new(1,1,1),1536,864,768,432,0)
	gradient(air,{{0,"0C1848"},{.28,"164DAE"},{.54,"3F91DE"},{.71,"72C9FD"},{.9,"FFE0B6"},{1,"FFAB61"}},72)
	local banks={}
	-- Banks fly past at three different depths. Backlit caps sit above blue shadows.
	for i=1,12 do
		local depth=math.floor((i-1)/4)
		local bank=rect(air,1+depth,WHITE,1,1,0,0,0)
		local width=(680+240*depth)*rng:NextNumber(.84,1.12)
		shape(glow(bank,1,hex("87B7F3"),SMOKE),width*1.32,width*.38,0,0,.97)
		for j=-2,2 do
			local r=width*rng:NextNumber(.32,.57)*(1-.135*math.abs(j))
			local x,y=width*j*.133,-r*rng:NextNumber(.13,.33)
			shape(glow(bank,2,hex("FFEDD3"),SMOKE),r,r*.78,x,y,.95,rng:NextNumber(-12,12))
			shape(glow(bank,3,hex("A6D3FF"),SMOKE),r*1.15,r*.61,x,y+r*.19,.93)
		end
		banks[i]={bank,((i-1)%4)*482+rng:NextNumber(-146,175),i*.61,.52+.48*depth}
	end
	return function(t,camera)
		if t>=2.15 then
			if plate.Parent then plate:Destroy() end
			return
		end
		-- Camera.ViewportSize omits the cutout margins on phones.
		local size=root.AbsoluteSize
		local aspect=size.X/math.max(1,size.Y)
		local distance=94
		local height=2.06*distance*math.tan(math.rad(camera.FieldOfView*.5))
		plate.Size=V(height*aspect,height,.04)
		plate.CFrame=camera.CFrame*C(0,0,-distance)*A(0,pi,0)
		-- Use the same coordinate space at every aspect ratio so the planet stays round.
		surface.CanvasSize=Vector2.new(1536,1536/math.max(.52,aspect))
		local factor=math.max(1,1.778/math.max(.52,aspect))
		sky.Size=uv(1,1)
		sky.Position=uv(.5,.5)
		local fall=ease(t,-2,.22)
		stars.Position=px(768+37*fall,432-31*fall)
		limb.Position=px(768-85*fall,432+(factor-1)*355+104-359*fall)
		local entry=ease(t,.04,.23)
		air.Size=uv(1,1)
		air.Position=uv(.5,.5)
		air.BackgroundTransparency=1-entry
		for _,b in ipairs(banks) do
			b[1].Visible=entry>.7
			local row=(b[3]-math.max(0,t)*b[4])%1.96-.36
			b[1].Rotation= -15-8*math.sin(t)
			b[1].Position=px(b[2]+482*(.75-row),864*row*factor)
		end
	end
end

-- World-space streamers. The Beams' start points ride around the leading shoulder,
-- while their tips weave independently in the wake, giving a hot, torn outer edge.
local function wake(parent,height,rng)
	local center=part(parent,"Ablation")
	local blades={}
	for i=1,19 do
		local a,b=Instance.new("Attachment"),Instance.new("Attachment")
		a.Parent,b.Parent=center,center
		local trail=Instance.new("Beam")
		trail.Attachment0,trail.Attachment1=a,b
		trail.FaceCamera,trail.Segments=true,9
		local icy=i%5==0
		local filament=i%3==0 or icy
		trail.LightEmission,trail.LightInfluence=filament and .62 or .69,0
		if not filament then
			-- The neutral sprite keeps the incandescent colour while its mottled
			-- alpha breaks up each wide ribbon into tongues of flame.
			trail.Texture=SMOKE
			trail.TextureLength=rng:NextNumber(4,9)
			trail.TextureSpeed=rng:NextNumber(2,5.5)
		end
		trail.Color=ColorSequence.new({
			ColorSequenceKeypoint.new(0,icy and ICE or FIRE),
			ColorSequenceKeypoint.new(.13,icy and WHITE or (filament and hex("FFFEC4") or hex("FFB823"))),
			ColorSequenceKeypoint.new(.38,icy and hex("329FFF") or (filament and SUN or FIRE)),
			ColorSequenceKeypoint.new(1,icy and hex("6922E5") or hex("CD0618"))})
		trail.Transparency=NumberSequence.new({
			NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.16,.23),
			NumberSequenceKeypoint.new(.58,.44),NumberSequenceKeypoint.new(1,1)})
		trail.Width1=0
		trail.Parent=center
		local width=filament and rng:NextNumber(.037,.098) or rng:NextNumber(.26,.53)
		table.insert(blades,{trail,a,b,i*2.4,rng:NextNumber(1.18,3.1),width})
	end
	local fire=Instance.new("ParticleEmitter")
	fire.Texture=SMOKE
	fire.EmissionDirection=Enum.NormalId.Back
	fire.Rate=95
	fire.SpreadAngle=Vector2.new(12,12)
	fire.Speed=NumberRange.new(height*4,height*9)
	fire.Lifetime=NumberRange.new(.095,.28)
	fire.LockedToPart=true
	fire.Rotation=NumberRange.new(-180,180)
	fire.RotSpeed=NumberRange.new(-82,82)
	fire.Size=NumberSequence.new(height*.76,height*.075)
	fire.Transparency=NumberSequence.new(.42,1)
	fire.Color=ColorSequence.new(hex("FF9917"),hex("EB2411"))
	fire.LightEmission,fire.LightInfluence=.74,0
	fire.Enabled=false
	fire.Parent=center
	-- Thin fragments of hot material peel off tangent to the shell, then turn
	-- sharply into the slipstream. Analytic paths survive the two camera cuts.
	local sparks={}
	for i=1,34 do
		local spark=part(parent,"Ember")
		spark.Material=Enum.Material.Neon
		spark.Color=i%6==0 and ICE or (i%3==0 and SUN or FIRE)
		sparks[i]={spark,i*2.4,rng:NextNumber(),rng:NextNumber(1.9,4.2),rng:NextNumber(.41,1.46)}
	end
	return function(t,pos,direction,heat)
		local axis=math.abs(direction.Y)>.95 and Vector3.zAxis or Vector3.yAxis
		center.CFrame=CFrame.lookAlong(pos,direction,axis)*C(0,0,height*.25)
		fire.Enabled=heat>.17
		if heat<=0 then
			for _,e in ipairs(blades) do e[1].Enabled=false end
			return
		end
		for i,e in ipairs(sparks) do
			local spark,phase,delay,speed,spread=unpack(e)
			local q=(delay+t*speed)%1
			local angle=phase+sin(t*3.8+i)*.38
			local radial=V(cos(angle),sin(angle),0)
			local drift=radial*spread
			local velocity=drift+Vector3.zAxis*(.3+5.6*q)
			local p=(radial*.42+drift*q+Vector3.zAxis*(2.8*q*q+.3*q-.35))*height
			spark.CFrame=center.CFrame*CFrame.lookAlong(p,velocity)
			spark.Size=V(.028,.028,height*(.016+.085*q)*speed*.51)
			spark.Transparency=1-heat*(1-q*q)*ease(q,0,.11)
		end
		for i,e in ipairs(blades) do
			local beam,a,b,phase,length,width=unpack(e)
			local angle=phase+t*(.96+.28*sin(i))
			local radial=V(cos(angle),sin(angle),0)
			local tangent=V(-sin(angle),cos(angle),0)
			local pulse=sin(t*19+phase*3)
			local d=height*heat
			local start=radial*height*.40-V(0,0,height*.43)
			local tip=(radial*(.40+.31*pulse)+tangent*.47*sin(11*t+phase)+V(0,0,length*(.91+.24*pulse)))*d
			a.CFrame=CFrame.fromMatrix(start,radial,tangent)
			b.CFrame=CFrame.fromMatrix(tip,(Vector3.zAxis+tangent*.53).Unit,radial)
			beam.CurveSize0=d*(.47+.16*pulse)
			beam.CurveSize1=d*length*.39
			beam.Width0=d*width*(.94+.23*pulse)
			beam.Enabled=heat>.015
		end
	end
end

-- The bow shock travels with the egg. It leaves a series of expanding,
-- elliptical pressure waves perpendicular to the instantaneous velocity.
local function shocks(parent,height)
	local rings={}
	for layer=1,2 do
		local segments={}
		for i=1,30 do
			local p=part(parent,"Pressure")
			p.Material=Enum.Material.Neon
			p.Color=layer==1 and ICE or SUN
			table.insert(segments,p)
		end
		table.insert(rings,segments)
	end
	return function(t,pos,direction)
		local fade=ease(t,-.18,.22)*(1-ease(t,3.4,4.05))
		local axis=math.abs(direction.Y)>.95 and Vector3.zAxis or Vector3.yAxis
		local cf=CFrame.lookAlong(pos,direction,axis)
		for layer,list in ipairs(rings) do
			local phase=(t*1.44+(layer-1)*.5)%1
			local radius=(.36+1.8*phase^1.3)*height
			local depth=height*(-.31+phase*2.05)
			local width=.013*height*(1-phase*.7)
			local alpha=fade*(1-phase)^1.5
			for i,p in ipairs(list) do
				local theta=2*pi*i/#list
				p.Transparency=1-alpha*(.73+.2*sin(theta*4+t*21))
				if alpha>.01 then
					p.Size=V(width,2*pi*radius/#list*1.03,width*2.6)
					p.CFrame=cf*A(0,0,theta)*C(radius,0,depth)
				end
			end
		end
	end
end

local function lens(parent,rng,height)
	local layer=rect(parent,1,WHITE,1,1,0,0,0)
	layer.Size,layer.Position=uv(1,1),uv(.5,.5)
	local vapor,lines={},{}
	for i=1,15 do
		vapor[i]={glow(layer,1,i%3==0 and hex("CDEBFF") or WHITE,SMOKE),
			rng:NextNumber(),rng:NextNumber(),rng:NextNumber(.55,1.23)}
	end
	for i=1,48 do
		local f=rect(layer,2,i%4==0 and SUN or ICE,1,1,0,0,0)
		local grad=Instance.new("UIGradient")
		grad.Transparency=NumberSequence.new({
			NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.24,.05),NumberSequenceKeypoint.new(1,1)})
		grad.Parent=f
		lines[i]={f,rng:NextNumber(),rng:NextNumber(-1,1),rng:NextNumber(.35,1.37)}
	end
	local flare=glow(layer,3,hex("FF9736"))
	local halo=glow(layer,2,hex("FF6520"))
	local entry=rect(layer,4,hex("DCEDFF"),1,1,0,0,0)
	entry.Size,entry.Position=uv(1,1),uv(.5,.5)
	local function flash(t,c,width)
		return math.exp(-math.abs(t-c)/width)
	end
	return function(t,camera,pos,direction,hot)
		local size=parent.AbsoluteSize
		local w,h=size.X,size.Y
		local d=camera.CFrame:VectorToObjectSpace(direction)
		local angle=math.atan2(d.Y,-d.X)
		local dx,dy=cos(angle),sin(angle)
		local focus=camera:WorldToScreenPoint(pos)
		local offset=parent.AbsolutePosition
		local diameter=h*height/(2*math.max(focus.Z,1)*math.tan(math.rad(camera.FieldOfView*.5)))
		local fog=ease(t,.22,.85)*(1-ease(t,2.45,3.06))
		local blitz=.45*flash(t,.15,.066)+.88*flash(t,2.15,.152)+.32*flash(t,3.84,.07)
		entry.BackgroundTransparency=1-clamp(blitz,0,1)
		for _,a in ipairs(lines) do
			local q=(a[2]+a[4]*t*1.76)%1
			local side=a[3]*w*.72
			local rise=(q-.5)*h*2
			local f=a[1]
			f.Rotation=math.deg(angle)
			f.Position=px(.5*w+dx*rise-dy*side,.5*h+dy*rise+dx*side)
			f.Size=px(h*(.06+.28*a[4]),math.max(1,h*.002*a[4]))
			f.BackgroundTransparency=1-hot*(.21+.33*math.abs(a[3]))*sin(q*pi)*ease(math.abs(side),h*.18,h*.33)
		end
		for _,a in ipairs(vapor) do
			local q=(a[2]+t*.97*a[4])%1
			local x=(a[3]-.5)*1.56*w
			local y=(q-.5)*h*2.3
			local width=h*a[4]*1.34
			local opacity=(.47+.34*math.abs(a[3]-.5))*fog*sin(q*pi)^2
			shape(a[1],width,.54*width,.5*w+dx*y-dy*x,.5*h+dx*x+dy*y,opacity,math.deg(angle)+90)
		end
		local x,y=focus.X-offset.X+.52*diameter*dx,focus.Y-offset.Y+.52*diameter*dy
		shape(halo,diameter*3.85,diameter*1.58,x,y,hot*.29,math.deg(angle))
		shape(flare,h*1.92,h*.064,x,y,.28*hot+.65*blitz,-3)
	end
end

return function(world,root,egg,height,impact)
	local rng=Random.new(7259)
	local scene=Instance.new("Folder")
	scene.Name,scene.Parent="OrbitalEntry",world
	local glass=Instance.new("Frame")
	glass.Name="Flight"
	glass.BackgroundTransparency=1
	glass.Size=uv(1,1)
	glass.ZIndex,glass.Parent=1,root
	local backdrop=orbit(scene,rng,root)
	local tail=wake(scene,height,rng)
	local waves=shocks(scene,height)
	local vfx=lens(glass,rng,height)
	local done=false
	return function(t,camera,pos,direction)
		if done then return end
		if t>=impact or not egg.Parent then
			done=true
			scene:Destroy()
			glass:Destroy()
			return
		end
		local heat=ease(t,-.53,.32)*(1-ease(t,impact-.17,impact))
		backdrop(t,camera)
		tail(t,pos,direction,heat)
		waves(t,pos,direction)
		vfx(t,camera,pos,direction,heat)
	end
end
