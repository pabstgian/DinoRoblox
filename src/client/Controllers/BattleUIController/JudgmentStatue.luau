--!nonstrict
-- A stationary, hand-built icon in the court above the clouds. All movement
-- belongs to the light, the falling floor and the opposing trainer.
local V,C,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local pi=math.pi
local smooth,metal,lit=Enum.Material.SmoothPlastic,Enum.Material.Metal,Enum.Material.Neon
local ivory,linen,shade=RGB(255,247,220),RGB(224,212,190),RGB(172,169,174)
local gold,bronze,sun=RGB(246,178,47),RGB(147,78,30),RGB(255,215,94)
local red,crimson=RGB(186,27,37),RGB(108,12,31)
local hair,brown,glint=RGB(50,24,20),RGB(81,40,22),RGB(111,57,30)
local skin,skinD=RGB(202,137,91),RGB(154,84,53)
local onyx=RGB(39,28,47)

return function(set,start)
	local statue=Instance.new("Model")
	statue.Name="Christ of the Last Judgment"
	statue.Parent=set.folder
	local function block(n,size,cf,color,mat,alpha)
		return set.box(n,size,start*cf,color,mat or smooth,alpha,statue)
	end
	local function box(n,x,y,z,w,h,d,color,mat,roll)
		return block(n,V(w,h,d),C(x,y,z)*A(0,0,roll or 0),color,mat)
	end
	local function segment(n,a,b,w,d,color,mat)
		local cf=CFrame.lookAt((a+b)/2,b)*A(math.pi/2,0,0)
		return block(n,V(w,(a-b).Magnitude+.12,d),cf,color,mat)
	end
	-- Marble plinth, feet and layered linen.
	for i=0,3 do
		box("Plinth",0,.45+i*.83,0,17-i*1.8,.88,10-i,if i%2==0 then linen else ivory)
		box("Lip",0,.85+i*.83,0,17.2-i*1.8,.14,10.2-i,gold,metal)
	end
	for _,sign in {-1,1} do
		box("Foot",sign*2,3.88,1,2.19,.92,4.1,skin)
		box("Sandal",sign*2,3.47,1,2.35,.24,4.18,brown)
		box("Strap",sign*2,4.33,1.97,2.34,.18,.64,bronze)
	end
	for i=0,7 do
		box("Robe",0,5.03+i*.89,0,8.83-i*.38,1.04,5-i*.19,linen)
	end
	for i=-5,5 do
		local x=i*.73
		local col=if i%3==0 then linen else ivory
		local top=V(x*.69,11.53,1.88)
		local foot=V(x*1.12,4.25+.23*(i%3),2.57-.07*math.abs(x))
		segment("Fold",foot,top,.85,.51,col)
		segment("Trim",foot,foot:Lerp(top,.055),.88,.59,gold,metal)
	end
	box("Alb",0,14,0,7.66,5.6,4.46,ivory)
	box("Cord",0,11.67,0,7.85,.52,4.66,gold,metal)
	box("Belt",0,11.67,0,7.9,.18,4.7,sun,lit)
	box("Neck",0,17.45,.21,2.71,2.43,2.9,skin)
	for _,sign in {-1,1} do
		segment("Collar",V(0,14.29,2.3),V(sign*2,17,1.74),1,.58,linen)
		box("Sleeve",sign*4.16,15.16,0,2.88,3.6,4.3,ivory)
	end
	for i=0,3 do
		segment("Stole",V(-3.6,16.96-i*.63,2.35),V(3.52,13.31-i*.63,2.35),.84,.48,if i==3 then crimson else red)
	end
	segment("Stole edge",V(-3.6,17.3,2.62),V(3.5,13.65,2.62),.14,.14,gold,metal)
	box("Mantle",-3.66,11.82,.58,2.33,11.27,4.71,crimson,nil,-.085)
	for i=1,4 do
		box("Drape",-5+i*.55,11.86,3, .54,11.37-i*.21,.4,if i==1 then crimson else red,nil,-.096)
	end
	box("Embroidery",-3.43,9.32,3.3,.29,2.28,.14,gold,metal)
	box("Embroidery",-3.43,9.76,3.31,1.43,.29,.15,gold,metal)
	box("Clasp",.18,13.54,2.82,1.47,1.47,.25,bronze,metal,.785)
	box("Clasp",.18,13.54,3.01,1.19,1.19,.2,gold,metal,.785)
	box("Jewel",.18,13.54,3.18,.78,.78,.2,sun,lit,.785)
	-- Sculpted locks, beard and face, viewed from below as well as straight on.
	box("Hair",0,20.19,-.48,6.45,6.42,4.66,hair)
	box("Face",0,20.15,.81,5.12,5.26,3.79,skin)
	box("Beard",0,18.29,1.89,4.88,2.32,2.1,brown)
	box("Chin",0,17.37,1.94,3.72,1.25,1.98,hair)
	box("Nose",0,19.93,2.86,.71,1.29,.65,skinD)
	box("Nose",0,19.91,3.04,.58,1.23,.4,skin)
	box("Mouth",0,18.59,3.021,1.53,.16,.14,hair)
	for _,sign in {-1,1} do
		box("Eye",1.18*sign,20.46,2.78,1.21,.36,.19,onyx,nil,.045*sign)
		box("Iris",1.12*sign,20.45,2.91,.55,.28,.12,sun,lit)
		box("Brow",1.31*sign,21.05,2.81,1.64,.29,.33,hair,nil,.19*sign)
		box("Sideburn",sign*2.34,19.45,2.58,.51,2.02,.5,brown)
		box("Moustache",sign*.73,19,3.13,1.57,.44,.32,hair,nil,-.22*sign)
		for i=1,3 do
			box("Beard curl",sign*(i-.5)*.63,17.73+i*.17,2.89,.58,1.87-i*.23,.41,if i==1 then brown else hair,nil,-sign*.12)
		end
		box("Parting",sign*1.45,22.76,2.15,3.13,1.28,1.65,brown,nil,-.34*sign)
		for i=0,4 do
			local x=sign*(2.87+i*.29)
			local y=19.4-i*.46
			box("Lock",x,y,1.63-i*.64,.86,5.74+i*.41,1.31,if i%2==0 then brown else hair,nil,sign*.16)
			box("Curl",x+sign*.11,y-2.57-i*.17,1.72-i*.64,1.02,1.72,1.41,if i==0 then glint else hair,nil,-sign*.22)
		end
		box("Highlight",sign*1.35,23.13,3.01,2.77,.2,.08,glint,nil,-.34*sign)
	end
	-- Outstretched palm and an ornate hammer of judgment.
	segment("Sleeve",V(3.94,15.7,0),V(7.2,13.8,2.7),3.13,3.3,linen)
	segment("Cuff",V(6.67,14.08,2.3),V(7.24,13.8,2.79),3.37,3.6,gold,metal)
	box("Palm",7.76,14.18,4.49,2.21,.92,2.85,skin)
	for i=1,4 do box("Finger",6.42+.54*i,14.43,6.12,.47,.72,1.56-.11*math.abs(i-2),skin) end
	box("Thumb",6.57,14.57,4.89,.68,.84,1.48,skin)
	local elbow=V(-6.76,14.1,1.79)
	local hand=V(-7.34,13.65,5.48)
	segment("Sleeve",V(-4.1,15.35,0),elbow,3.48,3.47,ivory)
	segment("Sleeve",elbow,elbow:Lerp(hand,.73),3.17,3.19,linen)
	segment("Cuff",elbow:Lerp(hand,.56),elbow:Lerp(hand,.74),3.35,3.32,gold,metal)
	segment("Cuff",elbow:Lerp(hand,.58),elbow:Lerp(hand,.62),3.38,3.34,sun,lit)
	-- The long axis of the head (+X) intersects the chest, even though the
	-- grip is 6.4 studs off that axis. Solve the right triangle in the pose plane.
	local reach=start:PointToObjectSpace(set.aim)-hand
	local dir=reach.Unit
	local lean=V(-1,.62,0)
	local side=(lean-dir*lean:Dot(dir)).Unit
	local sine=6.4/reach.Magnitude
	local cosine=math.sqrt(1-sine*sine)
	local strike=dir*cosine-side*sine
	local grip=CFrame.fromMatrix(hand,strike,side*cosine+dir*sine)
	block("Hand",V(2.18,2.24,2.09),grip*C(-.3,0,0),skinD)
	local function hammer(size,pos,color,mat,angle)
		block("Judgment",size,grip*C(pos)*A(0,0,angle or 0),color,mat)
	end
	hammer(V(.91,9.6,.91),V(0,1.61,0),brown)
	for i=-3,5 do hammer(V(1.08,.26,1.07),V(0,i+.06,0),gold,metal) end
	for i=1,4 do block("Grip",V(.84,.48,1.99),grip*C(.78,(i-2.5)*.53,0),skin) end
	block("Thumb",V(1.85,.75,.69),grip*C(.25,.69,1.01)*A(0,0,-.33),skin)
	hammer(V(7,3.54,3.53),V(0,6.4,0),bronze,metal)
	hammer(V(6.95,3,3.64),V(0,6.4,0),gold,metal)
	hammer(V(5.68,2.22,3.77),V(0,6.4,0),onyx)
	for _,d in {-1,1} do
		hammer(V(.89,4.51,4.34),V(3.75*d,6.4,0),gold,metal)
		hammer(V(.18,4.64,4.45),V(3.53*d,6.4,0),sun,lit)
	end
	hammer(V(2.97,2.97,3.91),V(0,6.4,0),gold,metal,.785)
	hammer(V(1.87,1.87,4),V(0,6.4,0),sun,lit,.785)
	local face=grip*C(4.2,6.4,0)
	for _,item in {{3.87,bronze},{3.5,gold},{3.08,onyx},{2.05,sun},{1.6,gold},{.89,sun}} do
		local size,color=item[1],item[2]
		face*=C(.067,0,0)
		block("Judgment seal",V(.13,size,size),face*A(size<=2.1 and pi/4 or 0,0,0),color,if color==sun then lit else metal)
	end
	-- Cruciform nimbus carved into the rear of the throne.
	box("Sanctuary",0,19,-3.7,1.12,19,.33,gold,metal)
	box("Sanctuary",0,21,-3.7,17,.92,.33,gold,metal)
	for i=1,48 do
		local cf=C(0,20.33,-3)*A(0,0,i*pi/24)
		block("Halo",V(.93,.44,.38),cf*C(0,6.83,0),sun,lit)
		block("Ray",V(.19,i%4==0 and 3.15 or 1.23,.19),cf*C(0,8.17,0),if i%4==0 then sun else gold,if i%4==0 then lit else metal)
	end
	return start*face*C(.07,0,0)
end
