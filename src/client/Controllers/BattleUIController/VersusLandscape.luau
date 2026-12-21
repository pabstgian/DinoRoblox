--!nonstrict
-- A small 3D valley for the VS camera. Trees come from the current MapNeu
-- biome. The terrain is built locally because Terrain can't render in a viewport.
local TweenService = game:GetService("TweenService")
local Kit = require(script.Parent.Parent.Parent.UIStyle.Kit)
local hex = Color3.fromHex
local v = Vector3.new
local cf = CFrame.new
local rot = CFrame.Angles
local themes = {
	Trias = {
		sky="339BD7", haze="FFE6A1", ground="DFA561", soil="B76031", rock="A24525", cap="F19A49",
		leaf="A4B438", water="41CFC4", peak="CE7951", trees={"Cycad","SparseConifer"},
	},
	Jura = {
		sky="168FDE", haze="D9FFF8", ground="7DB844", soil="508531", rock="566B69", cap="88C44D",
		leaf="50A53E", water="24CCE3", peak="6F9CA6", trees={"TreeFern","Ginkgo","Araucaria"},
	},
	Kreide = {
		sky="723D78", haze="FFA45B", ground="664449", soil="452E39", rock="432F3D", cap="8E4D44",
		leaf="D85125", water="FF6214", peak="733D50", trees={"Sequoia","Magnolia"},
	},
	Eiszeit = {
		sky="3365C1", haze="BFFFFF", ground="D9F4FF", soil="85BDE4", rock="5980AD", cap="F3FFFF",
		leaf="79DAFA", water="64D5FC", peak="87B1D4", trees={"SnowFir","Birch"},
	},
}

local function treesFor(age)
	local map = workspace:FindFirstChild("MapNeu")
	local region = map and map:FindFirstChild(age)
	local backdrop = region and region:FindFirstChild("Backdrop")
	-- 19.12.2026: auf dem Handy ausgeblendete Bäume zurückholen (Vorlagen für die Kulisse)
	pcall(function()
		(require(script.Parent.Parent:WaitForChild("PhoneModeController", 2) :: ModuleScript) :: any).restoreUnder(backdrop)
	end)
	local forest = backdrop and backdrop:FindFirstChild("Forest")
	local samples = {}
	if forest then
		for _,tree in forest:GetChildren() do
			local kind = tree.Name:match("^Tree_(%w+)_")
			if kind and tree:IsA("Model") and tree:FindFirstChildWhichIsA("BasePart") then
				if not samples[kind] or #tree:GetChildren() > #samples[kind]:GetChildren() then
					samples[kind] = tree
				end
			end
		end
	end
	return samples
end

return function(parent,age)
	local theme = themes[age] or themes.Trias
	local ice, lava = age=="Eiszeit", age=="Kreide"
	local p = {}
	for key,value in theme do
		if key ~= "trees" then p[key]=hex(value) end
	end
	local sky = Kit.new("Frame",{Name="Sky",Size=UDim2.fromScale(1,1),ZIndex=1,
		BackgroundColor3=Color3.new(1,1,1),gradient={color=ColorSequence.new({ColorSequenceKeypoint.new(0,p.sky),ColorSequenceKeypoint.new(.32,p.haze),ColorSequenceKeypoint.new(1,p.haze)})}},parent)
	local view = Kit.new("ViewportFrame",{Name="Valley",Size=UDim2.fromScale(1,1),ZIndex=1,
		Ambient=hex(if lava then "AB8190" else "A5B6CB"), LightColor=hex("FFE2AB"),
		LightDirection=v(.9,-1,-.32)},sky)
	local camera=Instance.new("Camera")
	camera.FieldOfView=42
	camera.CFrame=cf(-1.7,9,28)*rot(math.rad(-8),-.014,0)
	camera.Parent=view
	view.CurrentCamera=camera
	local random=Random.new(263)
	local function range(a,b) return random:NextNumber(a,b) end
	local trees=treesFor(age)
	local set=Instance.new("Model")
	set.Name=age
	local function block(name,frame,size,color,material)
		local part=Instance.new("Part")
		part.Name=name
		part.Anchored=true
		part.CanCollide=false
		part.CanTouch=false
		part.Size=size
		part.CFrame=frame
		part.Material=material or Enum.Material.Slate
		part.Color=color
		part.Parent=set
		return part
	end
	local function tree(x,y,z,h,i)
		local src=trees[theme.trees[(i-1)%#theme.trees+1]]
		if src then
			local model=src:Clone()
			model:ScaleTo(model:GetScale()*h/math.max(.1,model:GetExtentsSize().Y))
			model:PivotTo(cf(x,y,z)*rot(0,range(0,6),0))
			local bounds,size=model:GetBoundingBox()
			model:PivotTo(model:GetPivot()+v(0,y-bounds.Y+size.Y*.5-.15,0))
			model.Parent=set
		else
			block("Trunk",cf(x,y+h*.4,z),v(.1,.8,.1)*h,p.soil)
			for j=1,3 do
				block("Crown",cf(x,y+h*(.44+j*.15),z)*rot(0,j,0),v(.75-j*.14,.22,.75-j*.14)*h,p.leaf)
			end
		end
	end
	local function pillar(x,y,z,w,h,d,color,cap)
		local base=cf(x,y+h*.5,z)*rot(0,range(-.32,.32),0)
		block("Rock",base,v(w,h,d),color)
		block("Stratum",base*cf(0,h*.21,0),v(w*1.02,h*.09,d*1.02),color:Lerp(cap,.23))
		block("Rim",base*cf(0,h*.49,0),v(w*1.045,math.min(h*.14,1.2),d*1.045),cap)
	end

	-- Distant facets and overlapping cloud banks. Their depth separates the
	-- skyline from the close vegetation as the camera tracks across the valley.
	for i=-8,8 do
		local height=range(14,31)
		local x,z=i*22,range(-190,-147)
		local angle=range(-.27,.27)
		local top=cf(x,height,z)*rot(0,angle,0)*rot(0,0,math.pi/4)
		local w=height*1.14
		block("Peak",top*cf(-w/2,-w/2,0),v(w,w,42),p.peak:Lerp(p.haze,range(.21,.53)))
		if ice or age=="Jura" then
			block("Snow",top*cf(-w*.105,-w*.105,0),v(w*.22,w*.22,43),hex("E9FAFF"))
		end
		if i%4==0 and i~=0 then
			for j=-2,2 do
				block("Cloud",cf(x+j*11,31-math.abs(j)*1.9,-116),v(18,range(2,5),12),p.haze,Enum.Material.SmoothPlastic)
			end
		end
	end
	if lava then
		for _,x in {-26,50} do
			for j=0,7 do
				local width=50-j*5
				block("Basalt",cf(x,3+j*3.3,-102)*rot(0,.15*j,0),v(width,5,width),p.rock:Lerp(p.peak,.48))
			end
			block("Crater",cf(x,29,-102),v(14,1.7,15),p.water,Enum.Material.Neon)
			for j=1,6 do
				block("Vent",cf(x+math.sin(j)*2,29-j*3.4,-94+j*2.9)*rot(-.7,0,0),v(2.4,6,2),p.water,Enum.Material.Neon)
			end
		end
	end
	local sun=block("Sun",cf(-71,36,-254),v(24,24,24),if lava then hex("FF8224") else hex("FFF2BC"),Enum.Material.Neon)
	sun.Shape=Enum.PartType.Ball
	local flowMaterial=if lava then Enum.Material.Neon else Enum.Material.Ice
	local floorMaterial=if ice then Enum.Material.Snow elseif lava then Enum.Material.Basalt
		elseif age=="Trias" then Enum.Material.Sand else Enum.Material.Grass
	block("Valley",cf(0,-4,-57),v(240,6,70),p.water,flowMaterial)
	block("Arena",cf(0,-2,-7),v(160,4,82),p.ground,floorMaterial)
	for _,side in {-1,1} do
		local fall=if side<0 then -39 else 46
		for i=0,10 do
			local x=i*8*side
			local h=range(3,10)+math.abs(x)*.08
			if math.abs(x-fall)<12 then h=16 end
			local z=range(-91,-83)
			pillar(x,-4,z,range(10,17),h+4,19,p.rock:Lerp(p.haze,.28),p.cap)
			if i%2==0 then tree(x,h,z,range(5,10),i+1) end
		end
		-- Falls drop over a ledge, with separate bright ribbons and spray.
		pillar(fall,-3,-77,16,19,13,p.rock,p.cap)
		for j=-2,2 do
			local x=fall+j*1.6
			local tint=p.water:Lerp(if lava then hex("FFDE30") else p.haze,range(.05,if lava then .25 else .69))
			block("Cascade",cf(x,7,-68+range(0,.7))*rot(-.09,0,0),v(1.7,19,2.6),tint,flowMaterial)
			block("Lip",cf(x,16.36,-73),v(1.7,1,10),tint,flowMaterial)
			block("Foam",cf(x,0,-65)*rot(.3,j,.4),v(4,3,4),tint)
			if not ice then
				local streak=block("Stream",cf(x,16,-66.2),v(.55,range(1.4,4),.5),tint:Lerp(p.haze,.47),flowMaterial)
				TweenService:Create(streak,TweenInfo.new(range(.65,1.15),Enum.EasingStyle.Linear,
					Enum.EasingDirection.Out,-1,false,range(0,.25)),{Position=v(x,0,-64.8)}):Play()
			end
		end
		for i=0,8 do
			local x=side*(16+i*7)
			local z=range(-66,-54)
			local h=range(4,8)
			if math.abs(x-fall)<18 then continue end
			pillar(x,-3,z,11,h+3,12,p.rock,p.cap)
			tree(x,h,z,range(6,12),i+2)
		end
		for i=1,7 do
			local z=-48+i*6
			local x=side*((28-z)*.72+range(-3,4))
			local h=range(3,8)
			pillar(x,-2,z,range(5,11),h+2,9,p.rock,p.cap)
			tree(x,h,z,range(6,12),i)
			tree(x-side*4,0,z+2,range(4,7),i+1)
		end
		for i=1,14 do
			local z=range(-39,11)
			local x=side*((28-z)*range(.56,.73))
			local size=range(.38,1.6)
			block("Stone",cf(x,0,z)*rot(.3,i,.35),v(2,1.4,1.6)*size,p.rock:Lerp(p.cap,range(.1,.65)))
			for j=-1,1 do
				block("Tuft",cf(x+j*size*.4,.6*size,z+size)*rot(.3,j,-j*.6),
					v(.32,range(1.3,2.6),.45)*size,p.leaf:Lerp(p.cap,range(.1,.7)),Enum.Material.SmoothPlastic)
			end
		end
	end
	-- Irregular plates and chips on the ground, kept low under the teams.
	for i=1,65 do
		local z=range(-48,13)
		local x=(28-z)*range(-.8,.8)
		local w=range(.25,2.4)
		block("Ground",cf(x,-.041,z)*rot(0,range(-.7,.7),0),v(w*1.5,.1,w),
			p.ground:Lerp(if i%4==0 and i~=0 then p.haze else p.soil,range(.07,.24)),floorMaterial)
	end
	-- Sparse drifting pollen, snow or sparks, kept behind the portraits.
	for i=1,30 do
		local z=range(-40,5)
		local pos=v((28-z)*range(-.7,.7),range(.1,14),z)
		local w=range(.035,.12)
		local mote=block("Mote",cf(pos)*rot(.7,1,.55),v(w,w,w),
			if lava then hex("FFAC41") elseif ice then hex("FFFFFF") else hex("FFF489"),Enum.Material.Neon)
		TweenService:Create(mote,TweenInfo.new(4,Enum.EasingStyle.Linear),{
			Position=pos+v(range(1,4),if ice then -9 else range(1,6),1),Transparency=.65,
		}):Play()
	end
	set.Parent=view
	TweenService:Create(camera,TweenInfo.new(4,Enum.EasingStyle.Sine,Enum.EasingDirection.Out),{
		CFrame=cf(1.4,8.8,27)*rot(math.rad(-8),.014,0),
	}):Play()
end
