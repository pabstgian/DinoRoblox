--!nonstrict
-- The trainer drops down a ruined caldera. The camera looks towards +Z
-- for the reveal, with the mouth of the gate behind the landing site.
local V,C,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local pi,sin,cos=math.pi,math.sin,math.cos
local lit,rock,metal=Enum.Material.Neon,Enum.Material.Slate,Enum.Material.Metal
local basalt,iron,plum=RGB(28,21,37),RGB(52,34,46),RGB(83,42,53)
local rust,copper,brass=RGB(127,53,40),RGB(185,86,41),RGB(231,142,61)
local blood,melt,fire,core=RGB(124,22,21),RGB(221,53,12),RGB(255,111,16),RGB(255,194,62)
local floor=V(0,-116,-6.44)

local function gate(set)
	local base=C(floor+Z*25)
	local function piece(name,size,cf,tone,mat)
		return set.box(name,size,base*cf,tone,mat or rock)
	end
	local function slab(name,x,y,z,w,h,d,tone,roll,mat)
		return piece(name,V(w,h,d),C(x,y,z)*A(0,0,roll or 0),tone,mat)
	end
	-- An eclipsed sun behind the horns. The corona silhouettes their tips
	-- even when an arena weather event reduces ambient light.
	for i,item in {{57,RGB(116,24,23)},{51,RGB(161,37,17)},{46,RGB(207,61,16)},
		{42,RGB(250,99,21)},{39,RGB(255,157,41)},{37,RGB(75,15,27)}} do
		local sun=piece("Corona",V(.26,item[1],item[1]),C(0,22,5-i*.27)*A(0,pi/2,0),item[2],lit)
		sun.Shape=Enum.PartType.Cylinder
	end
	-- Successively hotter thresholds inside the open maw.
	slab("Gatehouse",0,11,4,30,24,6,basalt)
	for i,color in {blood,melt,fire,core} do
		local w=15-i*2
		slab("Furnace",0,4-i*.36,1-i*.13,w,11-i*.93,.35,color,0,lit)
		slab("Furnace",0,9-i*.87,1-i*.13,w*.67,3,.35,color,0,lit)
	end
	slab("Brow",0,19,.5,19,8,6,iron)
	slab("Crown",0,22,.6,14,6,6,basalt)
	slab("Keystone",0,17,-3.4,5,6,4,plum,pi/4)
	slab("Bridge",0,14,-4.7,3,6,3,iron)
	slab("Nasal cavity",0,12,-6.3,2.1,2.1,.38,basalt,pi/4)
	slab("Sigil",0,20,-5.6,3.3,3.3,.5,copper,pi/4,metal)
	slab("Sigil",0,20,-5.91,2.65,2.65,.31,basalt,pi/4)
	slab("Sigil",0,20,-6.14,1.28,1.28,.22,core,pi/4,lit)
	for _,d in {-1,1} do
		slab("Temple",d*10,14,0,5,13,7,iron,-d*.13)
		slab("Cheek",d*8.65,11,-2.15,6,4,6,plum,d*.52)
		slab("Jaw",d*8.77,5,-.75,5,12,6,basalt,d*.13)
		slab("Jaw ridge",d*8.08,5,-4,1.74,11,1.1,iron,d*.13)
		slab("Socket",d*5.45,15,-3.53,8.3,4.84,2.7,basalt,d*.32)
		slab("Ember eye",d*5.43,14.81,-4.99,6.53,2.41,.37,melt,d*.34,lit)
		slab("Iris",d*5.08,14.72,-5.24,5.45,1.28,.22,core,d*.34,lit)
		slab("Pupil",d*4.89,14.57,-5.45,.59,1.75,.17,basalt)
		slab("Scowl",d*6.35,17.37,-5,10,2.54,2.71,iron,d*.4)
		slab("Brow ridge",d*6.19,18.28,-6.41,9.7,.47,.46,rust,d*.4,metal)
		for i=1,3 do
			local x=d*(i-.49)*1.89
			local h=if i==3 then 5.4 else 2.12+.3*i
			slab("Maxilla",x,10.6,-3.6,2,2.6,4,plum,d*.08)
			slab("Fang",x,10-h*.31,-4.03,1.6,h*.72,2,copper,-d*.08)
			slab("Fang",x-d*.16,10-h*.8,-4,.89,h*.42,1.2,brass,-d*.12)
			slab("Tooth",x,.36,-4,1.38,1+i*.58,1.8,copper,d*.15)
		end
		-- Paired curling horns, thick at the base and swept back at the tips.
		for j,path in {
			{{8,20,0,6.8},{14,21.6,-1,6},{18,26,-1.8,4.9},{18.4,31,0,3.3},{16.6,35,3,1.85},{14,38,6,.52}},
			{{3.5,22,0,4.4},{6,26,-1,3},{7.4,30,0,1.6},{6.4,33,1,.51}},
		} do
			for i=1,#path-1 do
				local a,b=path[i],path[i+1]
				local p,q=V(d*a[1],a[2],a[3]),V(d*b[1],b[2],b[3])
				local cf=CFrame.lookAt(p,q)
				local len=(q-p).Magnitude
				for k=0,1 do
					local r=a[4]+(b[4]-a[4])*k*.5
					piece("Horn",V(r,r,len*.63),cf*C(0,0,-len*(.25+.5*k)),if k==0 then iron else basalt)
				end
				if i==2 or (i==3 and j==1) then
					piece("Ferrule",V(a[4]*1.09,a[4]*1.09,.84),cf,copper,metal)
				end
			end
		end
		for i=1,3 do
			local x=d*(14+i*5)
			local h=20-i*3
			slab("Bastion",x,h/2,3,5.2,h,8,basalt)
			slab("Parapet",x,h,3,6,1.7,8.7,iron)
			slab("Finial",x,h+2.6,3,2.9,4.6,3,iron)
		end
	end
end

-- The chains hang outside the camera's path. Their silhouette frames the fall.
local function chain(set,a,b,sag,n)
	local function at(t) return a:Lerp(b,t)-Y*(4*t*(1-t)*sag) end
	for i=1,n do
		local p,q=at((i-1)/n),at(i/n)
		local cf=CFrame.lookAt((p+q)/2,q)*A(0,0,if i%2==0 then .24 else 1.48)
		local length=(p-q).Magnitude+.59
		for _,d in {-1,1} do
			set.box("Link",V(.43,.49,length),cf*C(d*.84,0,0),iron,metal)
			set.box("Link",V(2.08,.49,.44),cf*C(0,0,d*length*.5),if d<0 then plum else iron,metal)
		end
	end
end

local function crater(set)
	local rng=Random.new(712)
	local box=set.box
	local base=C(floor)
	-- Incandescent sky behind overlapping silhouettes. The dark lip above
	-- the camera separates the caldera from the clouds during the plunge.
	for i=1,8 do
		local wall=base*A(0,i*pi/4,0)
		for j=0,7 do
			local c=blood:Lerp(RGB(40,10,29),j/7)
			box("Haze",V(58,14.2,2),wall*C(0,6+j*14,-63),c,lit)
		end
	end
	for i=1,28 do
		local ring=base*A(0,i*pi/14,0)
		local h=rng:NextNumber(39,86)
		box("Scarp",V(14,h,14),ring*C(0,h/2,-54),plum,rock)
		box("Vault",V(16,8,55),ring*C(0,96,-41),basalt,rock)
		local r=rng:NextNumber(19,28)
		for j=0,2 do
			local height=rng:NextNumber(7,16)
			box("Cornice",V(11,height,17),ring*C(0,92-j*7,-r-j*5)*A(.08,j*.04,.14*sin(i)),if j==1 then iron else basalt,rock)
		end
		local depth=rng:NextNumber(35,44)
		if math.abs(i-14)<=3 then depth+=13 end
		local rise=rng:NextNumber(16,43)
		for j=0,2 do
			local height=rise*(1-j*.23)
			local cf=ring*C(3*j,height*.5-1,-depth+j*3)*A(.05,0,.09*sin(i+j))
			box("Cliff",V(9-j,height+4,10),cf,if j==0 then iron else basalt,rock)
			box("Ledge",V(10-j,2,11),cf*C(0,height*.41,0),plum,rock)
		end
		if i%4==0 then
			local post=ring*C(0,0,-37)
			box("Pylon",V(7,78,8),post*C(0,38,0),basalt,rock)
			for j=1,3 do
				local cf=post*C(0,j*22,0)
				box("Collar",V(9,3,10),cf,iron,rock)
				box("Band",V(9.2,.54,10.2),cf,copper,metal)
			end
		end
	end
	for _,d in {-1,1} do
		local pier=base*C(24*d,0,29)
		box("Chain pier",V(6,79,7),pier*C(0,38,0),basalt,rock)
		for i=1,if set.low then 1 else 3 do
			box("Chain collar",V(7,2,8),pier*C(0,19*i+17,0),iron,metal)
			chain(set,floor+V(24*d,19*i+17,26),floor+V(34*d,19*i+8,-14),9,14)
		end
	end
	-- Overlapping shelves leave molten channels between plates. The open
	-- central pool reflects the flash and keeps the falling silhouette clear.
	box("Lava",V(135,2,135),base*C(0,-1,0),melt,lit)
	for i=1,32 do
		local radial=base*A(0,i*pi/16,0)
		local r=rng:NextNumber(7,12)
		local width=rng:NextNumber(1.4,2.7)
		local at=radial*C(0,0,-r)*A(0,rng:NextNumber(-.18,.18),0)
		box("Hot rim",V(width+.45,.24,5.5),at,fire,lit)
		box("Slag",V(width,.44,4.83),at,blood,lit)
		if i%4~=0 then box("Crust",V(width*.81,.63,4.33),at,iron,rock) end
		local ridge=radial*C(0,0,-rng:NextNumber(19,23))*A(0,.13*sin(i),0)
		local h=rng:NextNumber(1,3)
		box("Bank",V(4.6,h,12),ridge,basalt,rock)
		box("Shale",V(3.8,h+1.1,7),ridge*C(.31,0,-1.5),iron,rock)
		if math.abs(i-16)>3 and i%3~=1 then
			local peak=rng:NextNumber(6,15)
			for j=0,2 do
				local w=6-j*1.71
				box("Basalt tooth",V(w,peak*.5,w),ridge*C(0,peak*(.22+j*.32),-j),if j==0 then iron else basalt,rock)
			end
		end
	end
	for i=1,14 do
		local cf=base*A(0,i*pi/7,0)*C(0,0,-2.72)
		box("Hot stone",V(1.32,.86,2.58),cf,fire,lit)
		box("Broken ring",V(1.21,1.1,2.37),cf,iron,rock)
	end
	box("Impact slab",V(4.54,1.54,4.54),base,basalt,rock)
end

return function(set)
	crater(set)
	gate(set)
	local f=set.fx
	local function light(p,c,r,b)
		local a=Instance.new("Attachment",f.anchor)
		a.Position=floor+p
		local lamp=Instance.new("PointLight",a)
		lamp.Range=r
		lamp.Color=c
		lamp.Brightness=b
		return lamp
	end
	local glow=light(V(0,5,15),fire,26,2)
	light(V(-12,21,11),RGB(248,67,29),31,1.24)
	light(V(15,18,12),RGB(161,88,202),27,1.12)
	light(V(0,41,4),RGB(255,126,58),42,1.05)
	light(V(0,66,15),RGB(240,79,29),48,1.6)
	local splash=light(V(0,2,-3),fire,18,.5)
	return function(t,below,focus)
		local impact=math.clamp((t-25.92)/.9,0,1)
		glow.Brightness=1.8+.23*sin(t*5)+.13*cos(t*11)
		splash.Brightness=.43+sin(pi*impact)*.91
		-- Short curling sparks rise past the trainer. Keep the foreground clear.
		for i=1,if set.low then 38 else 88 do
			local q=i*2.4+t*.21
			local r=3.8+(i*4.43)%20
			local h=(i*17.43+t*(3+i%4))%40
			local p=V(cos(q)*r,math.max(floor.Y+.31,focus.Y-20)+h,floor.Z+sin(q)*r)
			local a=below*math.min(h,40-h,1)*(.7+.27*sin(i+t*4))
			local v=V(.13*sin(q*3),.08+.04*(i%5),.14*cos(q*3))
			f:ray(p-v,p,.04+i%3*.05,0,if i%3==0 then core else fire,a)
		end
		-- Hot eddies sweep around the point of impact and recede under the crust.
		for i=1,if set.low then 9 else 18 do
			local wave=t*.77+i*.618
			local q=i*2.4+t*(.29+.09*(i%3))
			local radius=4+wave%1*10
			local alpha=below*sin(pi*(wave%1))
			f:arc(floor+Y*.11,X,Z,radius,q,.67,.05,.43,fire,alpha)
			f:arc(floor+Y*.12,X,Z,radius+.14,q+.32,.36,.09,0,core,alpha)
		end
		if impact>0 and impact<1 then
			-- Leave a clear lane between the lens and the landing slab.
			local count=if set.low then 6 else 10
			for i=1,count do
				local q=-.53+(i-1)*(pi+1.06)/(count-1)
				local axis=X*cos(q)+Z*sin(q)
				local h=2.3+i%4
				local p=floor+axis*3.6+Y*.24
				local finish=p+axis*(5+i%3)
				local arch=Y*h*sin(pi*impact)
				local crest=p:Lerp(finish,impact)+arch
				f:ray(p,crest,.82,.37,fire,1-impact,arch*.89,axis*2-arch*.34)
				f:ray(crest,finish,.37,0,melt,1-impact,axis*2-arch*.34,-arch)
			end
		end
	end
end
