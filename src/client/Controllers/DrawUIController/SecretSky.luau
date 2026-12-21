-- A short orbital establishing shot gives way to the real sky and the live plaza.
local Sky = {reentry=require(script.Parent.SecretReentry)}
local hex = Color3.fromHex
local scale, px = UDim2.fromScale, UDim2.fromOffset
local center = Vector2.new(.5,.5)
local white = hex("FFFCE5")
local sin, cos, clamp = math.sin, math.cos, math.clamp

local function frame(parent, z, color, size, pos, opacity)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1-(opacity or 1)
	f.AnchorPoint = center
	f.Size, f.Position = size, pos
	f.ZIndex, f.Parent = z, parent
	return f
end

local function glow(parent,z,color)
	local g = Instance.new("ImageLabel")
	g.BackgroundTransparency = 1
	g.AnchorPoint, g.ZIndex = center,z
	g.Image = "rbxassetid://123953802071786"
	g.ImageColor3, g.Parent = color,parent
	return g
end

local function flare(g,x,y,w,h,a,angle)
	g.Visible = a > .005
	if not g.Visible then return end
	g.Size, g.Position = px(w,h),px(x,y)
	g.ImageTransparency, g.Rotation = 1-clamp(a,0,1),angle or 0
end


local function trail(anchor,width,lifetime,colors)
	local a,b=Instance.new("Attachment"),Instance.new("Attachment")
	a.Position,b.Position=Vector3.xAxis*width,-Vector3.xAxis*width
	a.Parent,b.Parent=anchor,anchor
	local streak=Instance.new("Trail")
	streak.Attachment0,streak.Attachment1=a,b
	streak.FaceCamera=true
	streak.WidthScale=NumberSequence.new(1,0)
	streak.Lifetime=lifetime
	streak.LightEmission=.42
	streak.Color=colors
	streak.Transparency=NumberSequence.new(.48,1)
	streak.Enabled=false
	streak.Parent=anchor
	return streak
end

function Sky.new(root,parent,base,camera,impact,split,roar,marine)
	local whole,mid=scale(1,1),scale(.5,.5)
	local anchor=Instance.new("Part")
	anchor.Name="Reentry"
	anchor.Anchored,anchor.CanQuery,anchor.CanCollide,anchor.CanTouch=true,false,false,false
	anchor.Transparency,anchor.Size=1,Vector3.one
	anchor.CFrame=base
	anchor.Parent=parent
	local plume=trail(anchor,1.53,.165,ColorSequence.new(hex("FF8018"),hex("E91B13")))
	local core=trail(anchor,.64,.105,ColorSequence.new(hex("FFE976"),hex("FF8511")))
	local sparks=Instance.new("ParticleEmitter")
	sparks.Texture="rbxasset://textures/particles/sparkles_main.dds"
	sparks.LightEmission=1
	sparks.Color=ColorSequence.new(white,hex("FF7D20"))
	sparks.Size=NumberSequence.new(.5,0)
	sparks.Speed=NumberRange.new(3,9)
	sparks.SpreadAngle=Vector2.new(170,170)
	sparks.Lifetime=NumberRange.new(.18,.64)
	sparks.Enabled=false
	sparks.Rate=115
	sparks.Parent=anchor
	local light=Instance.new("PointLight")
	light.Color,light.Range=hex("FFCB8F"),16
	light.Parent=anchor

	local glowBall=glow(root,2,hex("FF8F2F"))
	local flareLine=glow(root,3,white)
	local cloud=glow(root,2,if marine then hex("8BDFFF") else hex("FFBB63"))
	local beams={}
	for i=1,13 do
		beams[i]=glow(root,2,Color3.fromHSV((i/13+.61)%1,.52,1))
	end
	local flash=frame(root,5,white,whole,mid,0)
	for _,y in {0,1} do
		frame(root,7,hex("03020A"),scale(1,.143),scale(.5,y))
	end
	local dark=frame(root,8,hex("05040A"),whole,mid)
	local fired=false
	local previous=0
	return function(t,pos)
		local age,burst,cry=t-impact,t-split,t-roar
		local heat=clamp(1-age*3,0,1)*clamp((t+.6)*1.34,0,1)
		plume.Enabled=t>=.29 and age<0
		core.Enabled=t>=.15 and age<0
		sparks.Enabled=t>=-.45 and age<0
		local pulse=math.exp(-math.abs(age)*4)+math.exp(-math.abs(burst)*4)+.54*math.exp(-math.abs(cry)*4)
		local charge=clamp((t-5.65)/1.23,0,1)*clamp(1-burst*1.55,0,1)
		if not fired and age>=0 then
			fired=true
			sparks.Enabled=false
			sparks:Emit(70)
		end
		if previous<split and t>=split then
			sparks:Emit(58)
			if marine then light.Color=hex("78E5FF") end
		end
		previous=t
		anchor.CFrame=base*CFrame.new(pos+Vector3.yAxis*(if age<0 then 1.3 else .15))
		light.Brightness=.19+heat*.31+charge*.64+pulse*1.25
		local h=root.AbsoluteSize.Y
		local offset=root.AbsolutePosition
		local origin=Vector3.new(offset.X,offset.Y,0)
		local screen=camera:WorldToScreenPoint(base*pos)-origin
		local d=h*2.15/(math.tan(math.rad(camera.FieldOfView*.5))*math.max(screen.Z,1))
		local x,y=screen.X,screen.Y
		flare(glowBall,x,y,d*1.82,d*1.82,.21*heat+.26*charge+.45*pulse)
		flare(flareLine,x,y,h*1.64,h*.042,.63*pulse+.43*charge+.13*heat)
		local birth=clamp((burst+.16)*4,0,1)*clamp((1.56-burst)*.85,0,1)
		local ground=camera:WorldToScreenPoint(base.Position)-origin
		flare(cloud,ground.X,ground.Y-h*.08,h*1.65,h*.49,.4*birth+.48*pulse)
		for i,b in beams do
			local tilt=(i-7)*.144+.034*sin(5*t+i)
			local dist=h*(.32+.1*sin(i*3))
			flare(b,ground.X+sin(tilt)*dist,ground.Y-cos(tilt)*dist,h*(.061+.072*sin(i)^2),dist*3,
				(.32+.09*sin(i*6+t*4))*birth,math.deg(tilt))
		end
		flash.BackgroundTransparency=1-clamp(.54*math.exp(-math.abs(age)*13)+.7*math.exp(-math.abs(burst)*9)
			+.13*math.exp(-math.abs(cry)*10)+clamp((t-11.92)/.41,0,1),0,1)
		dark.BackgroundTransparency=clamp((t+2)*3.6,0,1)
	end
end

return Sky
