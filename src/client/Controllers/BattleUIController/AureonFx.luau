--!nonstrict
-- Himmelsurteil. The small attacks and the cinematic use the same wing, seal
-- and lance shapes, with their own timings. Hit markers own the impact.
local Rays=require(script.Parent.GodlyRays)
local Sun={}
local V=Vector3.new
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local sin,cos,pi=math.sin,math.cos,math.pi
local tau=pi*2
local rgb=Color3.fromRGB
local white=rgb(255,255,242)
local gold=rgb(255,164,31)
local cyan=rgb(47,225,255)
local blue=rgb(13,91,248)
local function sat(t) return math.clamp(t,0,1) end
local function ease(t)
	t=sat(t)
	return t*t*(3-2*t)
end

-- Outlined eight-point solar seal with counter-rotating rings.
function Sun.seal(f,p,x,y,r,t,a,detail)
	if a<.02 then return end
	local w=r*.012
	f:ring(p,x,y,r,w,gold,a)
	f:ring(p,x,y,r*.932,w*.55,white,a*.9)
	for i=1,4 do
		local q=t*.75+i*pi/2
		f:arc(p,x,y,r*1.054,q,1.2,w*2.3,0,cyan,a)
	end
	local n=detail and 8 or 4
	for i=1,n do
		local u=i*tau/n-t*.22
		local axis=x*cos(u)+y*sin(u)
		local side=y*cos(u)-x*sin(u)
		local pt=p+axis*(r*.98)
		local sharp=r*(if i%2==0 then .24 else .14)
		f:diamond(pt,axis,side,sharp,.055*r,w*.79,gold,a)
		f:ray(pt-axis*(r*.12),pt+axis*(sharp*1.28),w*2.6,0,white,a)
		if detail and not f.low then
			f:ray(p+axis*(r*.53),pt,w*.26,w*.56,gold,a*.75,side*r*.27,axis*r*.38)
			f:ray(p+axis*(r*.53),pt,w*.26,w*.56,gold,a*.75,-side*r*.27,axis*r*.38)
		end
	end
end

-- Each flight feather sweeps from the living wing, with a tapered vein of light.
function Sun.wings(f,actor,t,open,fade)
	if fade<=.02 then return end
	local shoulder=f:at(actor.model.Body.Position)
	for _,sign in {-1,1} do
		local tip=actor.model:FindFirstChild(if sign<0 then "WingTipL" else "WingTipR")
		local joint=if tip then f:at(tip.Position) else shoulder+V(-5,19,14*sign)
		local root=shoulder:Lerp(joint,.42)
		local n=f.low and 5 or 9
		for i=0,n-1 do
			local v=i/(n-1)
			local k=ease(open*1.65-.65*v)
			local drift=sin(t*3.1-v*3)*1.65
			local base=root:Lerp(joint,.74-.68*v)
			local to=shoulder+V(-16-15*v,39-39*v+drift,sign*(27+23*sin(v*2.2)))
			local endAt=base:Lerp(to,k)
			local h0=V(-9,8-7*v,sign*11)*k
			local h1=V(-5,9-4*v,sign*6)*k
			local weight=(2.4+2.7*(1-v))*k
			f:ray(base,endAt,weight*1.8,0,blue,fade*.44,h0,h1)
			f:ray(base,endAt,weight,0,cyan,fade*.67,h0,h1)
			f:ray(base+Y*k,endAt+Y*k,weight*.39,0,white,fade,h0,h1)
			f:ray(base-Y*.5,endAt+Y*1.6,weight*.18,0,gold,fade,h0,h1)
			if i%2==0 then f:star(endAt,X,1.55*k,white,fade) end
		end
	end
end

-- A faceted point, gold edge, split guard and trailing shaft all share the same axis.
function Sun.lance(f,tip,dir,side,len,a,hero)
	if a<.02 or len<.05 then return end
	local back=tip-dir*len
	local center=tip-dir*(len*.52)
	local w=len*.093
	f:ray(center,tip,w*3.1,0,blue,a*.62)
	f:ray(back,center,0,w*3.1,cyan,a*.64)
	f:ray(center,tip,w*1.41,0,cyan,a)
	f:ray(back,center,0,w*1.41,white,a)
	f:ray(back-dir*len*.62,tip,0,w*.35,white,a)
	for _,sign in {-1,1} do
		local edge=center+side*w*.94*sign
		f:ray(edge,tip,w*.22,0,gold,a)
		f:ray(back,edge,0,w*.21,gold,a)
		if hero then
			local guard=back+dir*len*.21+side*sign*w*3
			f:ray(center,guard,w*.59,0,gold,a,-dir*w*1.6,side*sign*w*1.6)
			f:ray(center+dir*w*.26,guard+dir*w*.12,w*.23,0,white,a,-dir*w*1.6,side*sign*w*1.6)
			f:ray(edge+side*w*.5*sign,tip-dir*len*.12,w*.28,0,white,a)
		end
	end
	if hero then
		f:diamond(center,dir,side,w*1.9,w*1.28,w*.12,white,a)
		f:star(center,side,w*2.4,white,a)
	end
end

function Sun.shatter(f,foot,center,t,k,blocked)
	if t<0 or t>=1 then return end
	local age=1-(1-t)^3
	local fade=1-ease((t-.21)/.79)
	local r=(blocked and 14 or 35)*k
	local floor=foot+Y*.39
	f:ring(floor,X,Z,r*age,1.53*k*(1-t),gold,fade)
	f:ring(floor+Y*.2,X,Z,r*age*.91,.47*k,white,fade)
	f:ring(floor+Y*(age*5),X,Z,r*age*.84,.69*k,cyan,fade*.9)
	f:burst(center,t,r,cyan,gold,if f.low then 16 else 34)
	f:star(center,X,r*1.2*(1-ease(t*2.6)),white,fade)
	if blocked then return end
	for i=1,if f.low then 6 else 12 do
		local angle=tau*i/(if f.low then 6 else 12)
		local dx=V(cos(angle),0,sin(angle))
		local base=floor+dx*age*r*.42
		local top=base+(dx*.47+Y)*r*(.45+.56*(i%3)*.5)*sin(t^.62*pi)
		f:ray(base,top,2.65*k,0,if i%2==0 then gold else cyan,fade)
		f:ray(base,top,k,0,white,fade)
	end
end

-- The arena effect clock supports slow motion, replay and cancel in AttackLab.
local function play(ctx,actor,length,draw)
	local folder=Instance.new("Folder")
	folder.Name="Heaven's Judgment"
	folder.Parent=ctx.folder
	ctx.add(folder)
	local f=Rays.forActor(folder,actor,ctx.q<2)
	local function frame(_,t)
		if t>=length or not actor.model.Parent or not folder.Parent then
			folder:Destroy()
			return false
		end
		f:begin()
		draw(f,t)
		f:finish()
		return true
	end
	ctx.step(frame)
end

function Sun.cast(ctx,actor,duration,super)
	local windup=math.max(duration,.12)
	play(ctx,actor,windup+.15,function(f,t)
		local u=sat(t/windup)
		local power=ease(u*3.2)
		local fade=power*(1-ease((t-windup+.04)/.18))
		local point=f:at(ctx.tgt())
		local foot=f:at(ctx.ground())
		local pivot=point:Lerp(foot,.1)
		local wing=if super then .89 else .71
		Sun.wings(f,actor,t,power*wing,fade*.81)
		local size=math.clamp(ctx.tgtHeight/f.scale*.55,10,21)
		local summit=pivot+Y*math.clamp(size+12,22,30)-X*4
		Sun.seal(f,summit,X,Z,size*(.52+.48*power),t*2,fade,true)
		f:ring(foot+Y*.4,X,Z,size*power,.42,cyan,fade)
		-- Volley lifts in an arc and folds in on the locked target.
		local n=if super then 6 else 4
		local function path(i,u)
			local sign=if i%2==0 then 1 else -1
			local origin=V(2,24,sign*10)
			local apex=summit+V((i-(n+1)*.5)*9,3+3*(i%2),sign*(5+i))
			local v=ease(u/.69)
			local dive=sat((u-.68)/.32)^2
			return (origin:Lerp(apex,v)+Y*sin(v*pi)*14):Lerp(pivot,dive)
		end
		for i=1,n do
			local q=sat((u-i*.027)/(1-i*.027))
			local p=path(i,q)
			local v=p-path(i,math.max(.001,q-.037))
			local aim=pivot-p
			local lock=if aim.Magnitude>.01 then aim.Unit else -Y
			local dir=if v.Magnitude>.1 then v.Unit:Lerp(lock,ease((q-.29)/.34)) else lock
			if dir.Magnitude<.01 then dir=-Y end
			dir=dir.Unit
			local normal=Z:Cross(dir)
			local length=12+5*(i%2)
			Sun.lance(f,p,dir,if normal.Magnitude>.01 then normal.Unit else X,length,fade,false)
			f:ray(path(i,math.max(0,q-.25)),p,0,1.48,cyan,fade*.62)
		end
		if super then
			local tip=pivot+V(-5,24,0)*(1-sat((u-.7)/.3)^2)
			Sun.lance(f,tip,V(.2,-1,0).Unit,X,30,power*fade,true)
		end
	end)
end

function Sun.impact(ctx,actor,super,blocked)
	local length=if super then 1.18 else .94
	local target,ground=ctx.tgt(),ctx.ground()
	play(ctx,actor,length,function(f,t)
		local age=t/length
		local p=f:at(target)
		local floor=f:at(ground)
		local k=if super then 1.23 else .94
		Sun.shatter(f,floor,p,age,k,blocked)
		local bright=1-ease(age*1.95)
		if not blocked then
			f:ray(floor,floor+Y*100,14*k*bright,1,cyan,bright*.72)
			f:ray(floor,floor+Y*100,6.3*k*bright,1,white,bright)
			for i=1,6 do
				local a=i*pi/3+age
				local q=floor+V(cos(a),0,sin(a))*k*(14+age*6)
				f:ray(q,q+Y*70,1.45*k,0,gold,bright)
			end
		end
	end)
end

function Sun.strike(ctx,actor,index)
	local hit=ctx.tgt()
	play(ctx,actor,.39,function(f,t)
		local age=t/.39
		local p=f:at(hit)
		local r=math.clamp(ctx.tgtHeight/f.scale*.5,6,19)
		local u=V(.67,.63*(if index%2==0 then 1 else -1),.31).Unit
		local up=V(-u.Y,u.X,0).Unit
		local angle=-2.8+age*2
		for i=1,3 do
			f:arc(p+Z*r*.38,u,up,r*(.79+i*.084),angle,2.1,0,1.4-i*.25,({gold,white,cyan})[i],1-age)
		end
		f:star(p+Z*r*.38,X,r*(1-age),white,1-age)
	end)
end

return Sun
