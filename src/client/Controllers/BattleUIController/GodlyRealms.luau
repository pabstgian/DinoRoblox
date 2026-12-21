--!nonstrict
-- A sky bridge and the cavern beneath it. The gap in the bridge and the shaft
-- are aligned, so the falling trainer travels continuously between the sets.
local Statue=require(script.Parent.JudgmentStatue)
local Rays=require(script.Parent.GodlyRays)
local V,C,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local pi,sin,cos=math.pi,math.sin,math.cos
local lit,stone,metal=Enum.Material.Neon,Enum.Material.SmoothPlastic,Enum.Material.Metal
local marble,snow,sky,blue=RGB(232,234,255),RGB(255,249,232),RGB(125,202,255),RGB(60,109,175)
local gold,shine,deep=RGB(238,168,46),RGB(255,213,85),RGB(108,65,36)
local abyss=require(script.Parent.GodlyAbyss)
local Set={}

local function paradise(set)
	local angel,rng,box=set.angel,set.random,set.box
	local h=set.h
	local base=C(0,h,-21)
	local runner=if angel then RGB(145,24,38) else RGB(46,105,191)
	local function slab(name,x,y,z,w,d,l,c,mat,rot)
		return box(name,V(w,d,l),C(x,y,z)*(rot or C()),c,mat)
	end
	local function column(x,y,z,scale)
		local origin=C(x,y,z)
		local function layer(height,width,thick,c,mat)
			box("Cornice",V(width,thick,width)*scale,origin*C(0,height*scale,0),c,mat)
		end
		layer(.8,5.54,1.6,marble)
		layer(1.58,5.36,.21,gold,metal)
		layer(2.02,4.4,.77,snow)
		layer(2.53,3.95,.31,gold,metal)
		layer(10.54,3.24,16,marble)
		for _,s in {-1,1} do
			for _,r in {-1,1} do
				box("Flute",V(.49,15.73,.49)*scale,origin*C(s*1.53*scale,10.5*scale,r*1.53*scale),snow)
			end
			box("Gilding",V(.16,15.8,.09)*scale,origin*C(0,10.57*scale,s*1.65*scale),gold,metal)
		end
		layer(18.43,3.77,.41,gold,metal)
		layer(18.99,4.35,.69,snow)
		layer(19.45,5.37,.29,shine,lit)
		layer(20.03,5.7,.89,marble)
		layer(20.65,4.74,.43,gold,metal)
	end
	-- A banded, self-lit sky stays blue even if a meteor darkens the lobby.
	for i=1,4 do
		local wall=A(0,i*pi/2,0)
		for j=0,9 do
			local color=RGB(124,177,225):Lerp(RGB(39,82,171),j/9)
			box("Horizon",V(247,13.14,1),wall*C(0,3+j*13,-122),color,lit)
		end
	end
	box("Zenith",V(249,1,249),C(0,125,0),RGB(39,82,171),lit)
	-- Sunlit cloud banks with a darker blue underside.
	for i=1,(set.low and 40 or 69) do
		local q=i*2.4
		local radius=rng:NextNumber(18,93)
		local p=V(cos(q)*radius,rng:NextNumber(-9,if radius>42 then 13 else -2),sin(q)*radius)
		local length=math.min(radius*.64,rng:NextNumber(11,26))
		local layer=C(p)*A(0,q*.35,0)
		box("Cloud",V(length*1.43,4,length*.69),layer*C(0,-2.4,0),RGB(141,180,230))
		box("Cloud",V(length*1.28,4.2,length*.81),layer,RGB(197,219,255))
		box("Cloud",V(length,3.8,length*.73),layer*C(.6,2.7,0),marble)
		box("Cloud",V(length*.58,2.33,length*.52),layer*C(1,5,0),snow)
	end
	for _,d in {-1,1} do
		for i=1,7 do
			local p=V(d*rng:NextNumber(14,22),-3-i%3,30-i*7)
			box("Mist",V(12,4,9),C(p),RGB(196,218,250))
			box("Mist",V(9,3,7),C(p+Y*2.7),marble)
		end
	end
	-- Low terraces hide the cavern until the trap opens. Leave the center
	-- clear so the fall travels through open air at every camera angle.
	for i=1,24 do
		local q=i*pi/12
		local lane=C(0,-9,-6)*A(0,q,0)
		box("Cloud shelf",V(12,6,33),lane*C(0,0,-25),RGB(174,205,246))
		box("Cloud shelf",V(18,5,25),lane*C(0,3,-31),marble)
		box("Cloud shelf",V(22,6,27),lane*C(0,5,-42),snow)
		for j=1,3 do
			local size=11+7*((i*.39+j*.14)%1)
			local cf=lane*C((j-2)*7,10+4*sin(i+j),-38-j*5)
			box("Billow",V(size,7,size),cf,RGB(214,237,255))
			box("Billow",V(.78*size,4,.81*size),cf*C(1,4,0),snow)
		end
	end
	-- The bridge leads directly to the throne or the arch of light.
	for i=0,17 do
		local lift=if angel then 0 else math.min(14,i)*.72
		local z=14-i*1.46
		local step=Instance.new("Model")
		step.Name="Step"
		step.Parent=set.folder
		local cf=C(0,lift,z)
		local function tile(sz,at,color,mat)
			return box("Stone",sz,cf*C(at),color,mat,nil,step)
		end
		tile(V(11,.94,1.5),V(0,-.5,0),snow)
		tile(V(10.99,.12,1.52),V(0,-.82,0),gold,metal)
		tile(V(4.47,.09,1.47),V(0,.012,0),runner)
		for _,d in {-1,1} do
			tile(V(.18,.084,1.48),V(d*2.34,.013,0),gold,metal)
			tile(V(.82,.24,1.45),V(d*5.07,.07,0),marble)
			tile(V(.065,.09,1.47),V(d*4.56,.012,0),shine,lit)
		end
		if i>=9 then table.insert(set.steps,{step,step:GetPivot(),i}) end
		if i%4==0 then
			for _,d in {-1,1} do
				local pos=V(d*5.86,lift,z)
				box("Pier",V(1.15,3.32,1.15),C(pos+Y*.87),marble)
				box("Gold",V(1.41,.29,1.41),C(pos+Y*2.53),gold,metal)
				box("Torch",V(.66,.66,.66),C(pos+Y*3.3)*A(.785,.615,0),shine,lit)
			end
		end
	end
	slab("Landing",0,h-1,-24.33,38,2,25,snow)
	slab("Cornice",0,h-1.76,-24.31,38.21,.22,25.21,gold,metal)
	slab("Carpet",0,h+.04,-19,4.56,.08,14.22,runner)
	for _,d in {-1,1} do
		column(d*15,h,-20,1.37)
		column(d*14,h,-31,1.49)
		column(d*18,h-5,4,1.08)
		column(d*20,h-6,20,.93)
		for i=1,5 do
			local x=d*(23+9*i)
			column(x,h-6,-48-(i%3)*6,1.03+i*.19)
			slab("Sky isle",x,h-8,-48-(i%3)*6,10,4,9,marble)
		end
		for i=1,4 do
			local y=h+2+i*4
			local x=d*(10.8-i*.37)
			slab("Banner",x,y,-30,3.19,4.25,.21,runner)
			slab("Banner trim",x+d*1.43,y,-29.8,.24,4.25,.21,gold,metal)
		end
	end
	-- Crown of the gate, stepped into a rounded arch.
	local arch=C(0,h+22,-27)
	for i=-14,14 do
		local cf=arch*A(0,0,i*pi/28)
		box("Arch",V(1.84,3.4,4),cf*C(0,14,0),marble)
		box("Gold",V(1.69,.47,4.21),cf*C(0,14.98,0),gold,metal)
		box("Light",V(1.51,.26,4.25),cf*C(0,12.38,0),shine,lit)
	end
	if angel then
		set.hammer=Statue(set,base)
	else
		for _,d in {-1,1} do
			local cf=C(d*12,h,-24)*A(0,d*.66,0)*C(-d*5.4,0,0)
			box("Door",V(10.8,24,1.3),cf*C(0,12,0),blue)
			for _,k in {-1,1} do
				box("Edge",V(.74,24,1.69),cf*C(k*5.12,12,0),gold,metal)
				box("Inlay",V(.15,22,1.72),cf*C(k*4.37,12,0),shine,lit)
			end
			for j=0,2 do box("Brace",V(10.8,.91,1.67),cf*C(0,.5+11.46*j,0),gold,metal) end
			for j=1,2 do
				local center=cf*C(0,6*j+(j-1)*6,.95)
				box("Star",V(4.97,4.97,.6),center*A(0,0,.785),gold,metal)
				box("Star",V(3.83,3.83,.77),center*A(0,0,.785),shine,lit)
			end
		end
		slab("Glory",0,h+12,-33,23,26,1,RGB(255,230,149),lit)
		slab("Glory",0,h+14,-33,18,31,1,RGB(255,250,201),lit)
	end
end

function Set.make(scene)
	local folder=Instance.new("Folder")
	folder.Name="BeyondTheArena"
	folder.Parent=scene.stage
	local origin=scene.arena.origin+V(0,430,0)
	local set={angel=scene.angel,h=if scene.angel then 0 else 10.08,folder=folder,low=scene.arena.lowQuality,
		origin=origin,random=Random.new(361),steps={},aim=V(0,4.05,-6.35)}
	set.box=function(n,size,cf,c,mat,alpha,parent)
		local p=Instance.new("Part")
		p.Name=n
		p.Anchored=true
		p.CanCollide=false
		p.CanQuery=false
		p.CanTouch=false
		p.CastShadow=false
		p.Material=mat or stone
		p.Color=c
		p.Transparency=alpha or 0
		p.Size=size
		p.CFrame=cf+origin
		p.Parent=parent or folder
		return p
	end
	set.fx=Rays.new(folder,C(origin),1,set.low)
	paradise(set)
	set.abyss=abyss(set)
	return set
end

function Set.update(set,t,drop,below,focus)
	local f=set.fx
	if below<1 then
		local h=set.h
		local center=V(0,h+21,-26)
		local color=if set.angel then shine else snow
		f:ring(center,X,Y,10.8,.19,color,.91)
		f:ring(center,X,Y,11.28,.088,shine,.91)
		for i=1,18 do
			local q=i*pi/9+t*.12
			local v=X*cos(q)+Y*sin(q)
			f:ray(center+v*11,center+v*(22+5*sin(3*q)),1.46,0,color,.51)
		end
		for i=1,if set.low then 16 else 41 do
			local p=V(sin(i*2.4)*13,(i*3.71+t*1.38)%24-2,cos(i*1.84)*17)
			f:star(p,X,.19+.19*sin(i+t*3),shine,.82)
		end
	end
	if drop>0 then
		for _,item in set.steps do
			local i=item[3]
			local age=math.clamp(drop-.046*math.abs(i-14),0,2)
			local d=if i%2==0 then -1 else 1
			item[1]:PivotTo((item[2]+V(d*age*age*14,age*2-age*age*16,(14-i)*age*2))*A(age*d,age*.9,age*d*1.34))
		end
	end
	if below>0 then set.abyss(t,below,focus) end
end
return Set
