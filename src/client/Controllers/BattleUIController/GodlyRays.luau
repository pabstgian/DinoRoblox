--!nonstrict
-- A reusable set of tapered ribbons. Coordinates are relative to the attacker,
-- with +X down the lane and the arena floor at Y=0.
local Rays={}
Rays.__index=Rays
local V,CF=Vector3.new,CFrame.new
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local sin,cos,pi=math.sin,math.cos,math.pi
local colors,opacity={},{}
for i=0,40 do opacity[i]=NumberSequence.new(1-i/40) end

function Rays.new(parent,frame,scale,low)
	local p=Instance.new("Part")
	p.Name="Rays"
	p.Transparency=1
	p.Anchored=true
	p.CanQuery=false
	p.CanCollide=false
	p.CanTouch=false
	p.CastShadow=false
	p.Size=Vector3.one
	p.CFrame=frame
	p.Parent=parent
	return setmetatable({anchor=p,scale=scale,frame=frame,low=low,pool={},used=0},Rays)
end

function Rays:at(world)
	return self.frame:PointToObjectSpace(world)/self.scale
end

function Rays:world(p)
	return self.frame:PointToWorldSpace(p*self.scale)
end

function Rays:begin()
	self.previous=self.used
	self.used=0
end

function Rays:finish()
	for i=self.used+1,self.previous do self.pool[i].beam.Enabled=false end
end

-- Optional tangent handles on the two endpoints give a cubic Bezier.
function Rays:ray(a,b,w0,w1,c,alpha,u,v)
	if alpha<.018 or math.max(w0,w1)<.002 then return end
	self.used+=1
	local item=self.pool[self.used]
	if not item then
		local a0=Instance.new("Attachment",self.anchor)
		local a1=Instance.new("Attachment",self.anchor)
		local beam=Instance.new("Beam")
		beam.Name="Filament"
		beam.Attachment0=a0
		beam.Attachment1=a1
		beam.FaceCamera=true
		beam.LightInfluence=0
		beam.LightEmission=.54
		beam.Brightness=1.85
		beam.Parent=self.anchor
		item={a=a0,b=a1,beam=beam}
		self.pool[self.used]=item
	end
	local k=self.scale
	local beam=item.beam
	item.a.Position=a*k
	item.b.Position=b*k
	if u and v and u.Magnitude>.0001 and v.Magnitude>.0001 then
		item.a.Axis=u.Unit
		item.b.Axis=v.Unit
		beam.CurveSize0=u.Magnitude*k
		beam.CurveSize1=v.Magnitude*k
		beam.Segments=if self.low then 6 else 11
	elseif beam.Segments~=1 then
		beam.CurveSize0=0
		beam.CurveSize1=0
		beam.Segments=1
	end
	beam.Width0=math.max(0,w0*k)
	beam.Width1=math.max(0,w1*k)
	if item.c~=c then
		colors[c]=colors[c] or ColorSequence.new(c)
		beam.Color=colors[c]
		item.c=c
	end
	local value=math.clamp(math.floor(alpha*40+.5),0,40)
	if value~=item.fade then beam.Transparency=opacity[value] item.fade=value end
	beam.Enabled=true
end

function Rays:arc(p,x,y,r,start,span,w0,w1,c,a)
	if a<=.018 or r<.01 then return end
	local count=math.max(1,math.ceil(math.abs(span)/(pi*.5)-.0001))
	local step=span/count
	local tangent=r*4/3*math.tan(step*.25)
	for i=1,count do
		local m=start+step*(i-1)
		local n=m+step
		local v1=x*cos(m)+y*sin(m)
		local v2=x*cos(n)+y*sin(n)
		local t1=y*cos(m)-x*sin(m)
		local t2=y*cos(n)-x*sin(n)
		self:ray(p+v1*r,p+v2*r,w0+(w1-w0)*(i-1)/count,w0+(w1-w0)*i/count,c,a,t1*tangent,t2*tangent)
	end
end

function Rays:ring(p,x,y,r,w,c,a)
	self:arc(p,x,y,r,0,2*pi,w,w,c,a)
end

function Rays:star(p,axis,r,c,a)
	if r<.005 or a<.02 then return end
	for _,sign in {-1,1} do
		self:ray(p,p+Y*r*sign,r*.16,0,c,a)
		self:ray(p,p+axis*r*.66*sign,r*.14,0,c,a)
	end
end

function Rays:diamond(p,up,side,height,width,w,c,a)
	for _,d in {-1,1} do
		self:ray(p+up*height,p+side*width*d,w*.5,w,c,a)
		self:ray(p+side*width*d,p-up*height,w,w*.5,c,a)
	end
end

function Rays:burst(p,t,r,c1,c2,count)
	if t<=0 or t>=1 then return end
	local k=1-(1-t)^3
	for i=1,count do
		local q=i*2.4
		local dir=V(cos(q),.18+1.23*((i*.618)%1),sin(q))
		local reach=r*(.37+.76*((i*.339)%1))
		local tip=p+dir*k*reach-Y*t*t*reach*.8
		local vector=(dir-Y*t*.72)*reach*(.04+.35*(1-t)^2)
		self:ray(tip-vector,tip,0,(.09+(i%4)*.066)*r/28,if i%3==0 then c1 else c2,1-t*t)
	end
end

function Rays.forActor(parent,actor,low)
	local base=actor.basePivot
	local dir=base.LookVector
	local frame=CFrame.fromMatrix(base.Position,dir,Y,dir:Cross(Y))
	return Rays.new(parent,frame,math.clamp(actor.size.Z/74,.2,1.85),low)
end

return Rays
