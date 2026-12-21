--!nonstrict
-- Opponent-only props. All positions below use the bridge's frame.
local V,C,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local pi,sin,cos=math.pi,math.sin,math.cos
local fire,lava=RGB(255,128,18),RGB(255,28,6)
local coal,red,horn,obsidian=RGB(39,13,29),RGB(113,23,31),RGB(238,171,103),RGB(21,14,30)
local brass,steel,edge=RGB(218,133,28),RGB(38,42,58),RGB(93,101,131)
local metal,lit=Enum.Material.Metal,Enum.Material.Neon
local Bindings={}
local function rigid(set,n)
	local list={}
	return function(i,cf,sz,c,mat)
		local p=list[i]
		if not p then
			p=set.box(n,sz,cf,c,mat)
			list[i]=p
		else
			p.CFrame=cf+set.origin
			if p.Size~=sz then p.Size=sz end
		end
	end
end

local function chain(set,length)
	local part=rigid(set,"Chain")
	return function(a,b,sag,t)
		local function point(k)
			return a:Lerp(b,k)+V(.21*sin(t*2+k*3),-sag,.08*cos(t))*sin(k*pi)
		end
		for i=1,length do
			local p,q=point((i-1)/length),point(i/length)
			local middle=(p+q)*.5
			local frame=CFrame.lookAt(middle,q)*A(0,0,i*pi/2+.38*sin(t+i))
			local l=(p-q).Magnitude+.26
			local n=i*4
			for k,d in {-1,1} do
				part(n+k,frame*C(d*.17,0,0),V(.113,.115,l),if i%4==0 then brass else steel,metal)
				part(n+2+k,frame*C(0,0,d*l*.5),V(.44,.116,.12),edge,metal)
			end
		end
	end
end

function Bindings.chains(set)
	local cross=chain(set,6)
	local leads={chain(set,13),chain(set,13)}
	local cuffs=rigid(set,"Shackle")
	return function(hands,t,drop,land)
		local points={}
		for i,hand in hands do
			local cf=hand-set.origin
			local p=cf.Position
			cuffs(4*i,cf,V(1.14,.72,1.13),steel,metal)
			cuffs(4*i+1,cf*C(0,.31,0),V(1.19,.12,1.18),brass,metal)
			cuffs(4*i+2,cf*C(0,-.31,0),V(1.19,.12,1.18),brass,metal)
			cuffs(4*i+3,cf*C(0,0,-.55),V(.34,.34,.19),brass,metal)
			local d=2*i-3
			local start=p+X*d*.44
			local tail=V(d*2.25,if drop==0 then .17 else p.Y-2.73+math.min(1,drop)*6,p.Z+5.87)
			tail=tail:Lerp(V(d*3.4,-115.52,-5.7),land)
			leads[i](start,tail,if drop==0 then .88 else .35,t)
			points[i]=p-Y*.27
		end
		if #points==2 then cross(points[1],points[2],.72,t) end
	end
end

-- The wrists travel on separate arcs. Each articulated finger has three
-- phalanges, a lit joint and a two-piece hooked talon.
local function hand(set,sign)
	local part=rigid(set,"Hellclaw")
	local index=0
	local pivot=Vector3.zero
	local function box(cf,sz,c,mat)
		index+=1
		part(index,cf.Rotation+pivot+(cf.Position-pivot)*.76,sz*.76,c,mat)
	end
	local function bone(a,b,w,d,c,mat)
		local cf=CFrame.lookAt((a+b)*.5,b,Y)
		box(cf,V(w,d,(a-b).Magnitude+.04),c,mat)
		return cf
	end
	return function(center,rise,grab,fall,t)
		index=0
		local left=sign<0
		pivot=center
		local dir=X*sign
		local base=center+dir*(14-3*grab)-Y*(15-12*rise+6*fall)+Z*(left and 2 or 1)
		local elbow=base+dir*2.4-Y*11+Z*3
		local palm=center+dir*(10-6.55*grab)-Y*(13-14.3*rise+2.37*grab)+Z*1.21
		local wrist=palm+dir*3.46-Y*2.83+Z*.6
		local arm=bone(elbow,wrist,4,4.86,coal)
		
		for i=0,4 do
			local cf=arm.Rotation+elbow:Lerp(wrist,.13+.171*i)
			box(cf*A(0,0,.19*i),V(5.18-i*.27,5.62-i*.23,2.4),if i%2==0 then red else coal)
			box(cf*C(0,0,1.14),V(5.21-i*.27,5.65-i*.23,.14),lava,lit)
			if i<3 then
				local spur=cf.Position
				bone(spur,spur+dir*(6-i*.86)+Y*2,1.32,1.45,obsidian)
				bone(spur+dir*(6-i*.86)+Y*2,spur+dir*(7-i*.86)+Y*3,.71,.68,fire,lit)
			end
		end
		local cuff=arm.Rotation+wrist
		box(cuff,V(4.85,4.99,2.36),obsidian)
		for _,d in {-1,1} do
			box(cuff*C(0,0,d*.96),V(5.14,5.22,.32),brass,metal)
			box(cuff*C(0,0,d*.64),V(4.96,5.1,.16),lava,lit)
		end
		bone(wrist,palm,3.7,3.53,red)
		local handFrame=C(palm)*A(.02,sign*(1.08-.57*grab),sign*(.14+.36*grab))
		box(handFrame,V(2.35,4.62,4.86),red)
		box(handFrame*C(sign*.78,0,0),V(1.34,4.18,5.03),obsidian)
		for j=1,3 do
			local cf=handFrame*C(sign*1.49,0,(j-2)*1.18)
			box(cf,V(.35,3.68,.62),coal)
			box(cf*C(sign*.205,0,0),V(.09,2.81,.14),lava,lit)
		end
		for j=1,5 do
			local thumb=j==5
			local z=if thumb then 2.33 else (j-2.5)*1.17
			local knuckle=(handFrame*C(0,thumb and -.76 or 2.02,z)).Position
			local len=if thumb then 1.62 else 2.28-.23*math.abs(j-2.5)
			local a=.27+.18*sin(t*3.6+j)+grab*1.04+.085*z
			local mid=knuckle+(Y*cos(a)-dir*sin(a)+Z*z*.107)*len
			if thumb then mid=knuckle-Z*1.38-dir*1.97+Y*.92 end
			local angle=a+.39+.85*grab
			local tip=mid+(Y*cos(angle)-dir*sin(angle)-Z*.09*z)*len*.79
			local claw=tip+(Y*cos(angle+.69)-dir*sin(angle+.69)-Z*.12*z)*1.32
			local point=claw+(Y*cos(angle+1.28)-dir*sin(angle+1.28))*1.12
			bone(knuckle,mid,1.02,1.14,red)
			box(C(knuckle),V(1.11,1.14,1.12),coal)
			bone(mid,tip,.88,.91,coal)
			box(C(mid),V(.94,.88,.85),lava,lit)
			bone(tip,claw,.67,.71,obsidian)
			bone(claw,point,.45,.47,horn)
			bone(tip-Z*.36,claw-Z*.36,.14,.16,lava,lit)
			bone(claw-Z*.18,point-Z*.18,.14,.14,fire,lit)
		end
	end
end

function Bindings.arms(set)
	local l,r=hand(set,-1),hand(set,1)
	return function(p,rise,grab,fall,t)
		l(p,rise,grab,fall,t)
		r(p+V(0,.27,-.65),rise,grab,fall,t+.17)
	end
end
return Bindings
