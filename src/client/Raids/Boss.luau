--!strict
-- Hand-authored additions in the rest coordinates of three DinoBuilder rigs.
-- Every piece travels with an existing carrier, including during jaw, neck
-- and tail articulation. The raid never modifies a shared builder template.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
local Models = require(Shared:WaitForChild("ModelData") :: ModuleScript)
local SantaForm = require(script.Parent:WaitForChild("SantaForm") :: ModuleScript) :: any
local KrampusForm = require(script.Parent:WaitForChild("KrampusForm") :: ModuleScript) :: any -- 22.12.2026 Boss der Drachenwelt
local Boss = {}

local rgb = Color3.fromRGB
local v = Vector3.new
local neon = Enum.Material.Neon
local metal = Enum.Material.Metal
local ice = Enum.Material.SmoothPlastic

type Design = {
	name: string, base: string, color: Color3, glow: Color3,
	palette: {[string]: Color3},
}

local designs: {[string]: Design} = {
	CinderKing = {
		name = "Cinder King", base = "TyrannosaurusRex",
		color = rgb(255, 83, 26), glow = rgb(255, 190, 54),
		palette = {
			g = rgb(129, 42, 33), gl = rgb(215, 64, 23), gd = rgb(60, 28, 35), gdd = rgb(36, 23, 35),
			b = rgb(188, 89, 45), bd = rgb(253, 115, 25), p = rgb(255, 106, 36), pd = rgb(150, 27, 19),
		},
	},
	Frostveil = {
		name = "Frostveil", base = "Spinosaurus",
		color = rgb(56, 180, 255), glow = rgb(146, 255, 255),
		palette = {
			g = rgb(42, 95, 155), gl = rgb(123, 201, 237), gd = rgb(30, 52, 113), gdd = rgb(13, 31, 70),
			b = rgb(200, 234, 250), bd = rgb(110, 216, 255), p = rgb(144, 236, 255), pd = rgb(27, 62, 101),
		},
	},
	Stormhorn = {
		name = "Stormhorn", base = "Triceratops",
		color = rgb(165, 111, 255), glow = rgb(255, 224, 77),
		palette = {
			g = rgb(75, 53, 136), gl = rgb(153, 101, 233), gd = rgb(36, 28, 76), gdd = rgb(26, 22, 49),
			b = rgb(182, 151, 219), bd = rgb(204, 149, 66), p = rgb(255, 206, 120), pd = rgb(85, 36, 99),
		},
	},
	-- Weihnachts-Boss (Config.Christmas.boss), Aussehen in SantaForm
	SantaClausRex = {
		name = "Santa Claus Rex", base = "TyrannosaurusRex",
		color = rgb(226, 34, 48), glow = rgb(120, 226, 255),
		palette = {
			g = rgb(125, 10, 23), gl = rgb(201, 162, 58), gd = rgb(23, 23, 31), gdd = rgb(15, 15, 21),
			b = rgb(36, 36, 46), bd = rgb(201, 162, 58), p = rgb(176, 58, 84), pd = rgb(96, 20, 40),
		},
	},
	-- 22.12.2026: Weihnachts-Boss der Drachenwelt (Config.Christmas.dragonBoss), Aussehen in KrampusForm
	KrampusDragon = {
		name = "Krampus Dragon King", base = "Blackgate",
		color = rgb(255, 78, 26), glow = rgb(255, 176, 40),
		palette = {
			g = rgb(60, 48, 64), gl = rgb(118, 24, 38), gd = rgb(40, 34, 48), gdd = rgb(28, 24, 34),
			b = rgb(150, 24, 34), bd = rgb(110, 16, 28), p = rgb(196, 22, 36), pd = rgb(142, 14, 32),
		},
	},
}

function Boss.info(id: string): Design
	return assert(designs[id], "Unknown raid boss " .. id)
end

local function paint(model: Model, id: string, design: Design)
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then continue end
		local name = p:GetAttribute("PartName") or p.Name
		local role = p:GetAttribute("Role")
		local pigment = design.palette[role]
		if (id == "Frostveil" and name:match("^sail")) or (id == "Stormhorn" and name:match("^horn_")) then
			-- Replace the stock sail/horns but keep all original rig carriers.
			p.Transparency = 1
			for _, layer in p:GetChildren() do
				if layer:IsA("Decal") then layer.Transparency = 1 end
			end
		elseif name:match("^eye[LR]$") or name:match("^streakTip") then
			p.Color = design.glow
			p.Material = neon
		elseif name:match("^pup[LR]$") then
			p.Size = v(p.Size.X, p.Size.Y, p.Size.Z * 0.48)
		elseif role == "w" and not p:GetAttribute("FaceInk") then
			p.Color = if id == "CinderKing" then rgb(255, 221, 148) else rgb(226, 253, 255)
		elseif pigment and not p:GetAttribute("FaceInk") then
			p.Color = pigment
			if (id == "CinderKing" and (role == "p" or name:match("^s%d+st%d+$"))) or name:match("^frillspot") then
				p.Material = neon
				p.Color = design.color
			end
		end
	end
end

local function sculpt(model: Model, scale: number)
	local origin = model:GetPivot()
	local function piece(joint: string, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, wedge: boolean?, corner: boolean?)
		local carrier = model:FindFirstChild(joint) :: BasePart
		local p: BasePart = if corner then Instance.new("CornerWedgePart") else Instance.new("Part")
		p.Name = name
		if wedge and p:IsA("Part") then p.Shape = Enum.PartType.Wedge end
		p.Size = size * scale
		p.CFrame = origin * (cf.Rotation + cf.Position * scale)
		p.Material = material or ice
		p.Color = color
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = material ~= neon and size.Magnitude > 0.8
		local weld = Instance.new("Weld")
		weld.Part0 = carrier
		weld.Part1 = p
		weld.C0 = carrier.CFrame:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Parent = model
	end

	local function frame(a: Vector3, b: Vector3): CFrame
		local up = if math.abs((b - a).Unit.Y) > 0.92 then Vector3.zAxis else Vector3.yAxis
		return CFrame.lookAt((a+b)/2, b, up)
	end

	local function bar(joint: string, name: string, a: Vector3, b: Vector3, width: number, depth: number, color: Color3, material: Enum.Material?)
		piece(joint, name, frame(a, b), v(width, depth, (b-a).Magnitude + 0.035), color, material)
	end

	-- Two opposing wedges form one tapered blade. Offset along local Y so
	-- their flat backs meet at the centre and the tip is at b.
	local function blade(joint: string, name: string, a: Vector3, b: Vector3, width: number, depth: number, front: Color3, back: Color3)
		local cf = frame(a, b)
		local size = v(width, depth / 2, (b-a).Magnitude)
		piece(joint, name, cf * CFrame.new(0, depth / 4, 0), size, front, ice, true)
		piece(joint, name, cf * CFrame.new(0, -depth / 4, 0) * CFrame.Angles(0, 0, math.pi), size, back, ice, true)
	end

	-- A four-sided point stays tapered in the head-on raid camera as well
	-- as in profile. Use the same corner convention as DinoBuilder teeth.
	local function spire(joint: string, name: string, a: Vector3, b: Vector3, width: number, depth: number, lit: Color3, dark: Color3)
		local cf = frame(a, b) * CFrame.Angles(-math.pi/2, 0, 0)
		local apex = Builder.Settings.cornerWedgeApex
		for i = 0, 3 do
			local x = if i%2 == 0 then width/2 else depth/2
			local z = if i%2 == 0 then depth/2 else width/2
			local offset = CFrame.Angles(0, i*math.pi/2, 0) * CFrame.new(-apex.X*x, 0, -apex.Z*z)
			piece(joint, name, cf * offset, v(x, (b-a).Magnitude, z), if i%2==0 then lit else dark, ice, false, true)
		end
	end

	return {piece = piece, bar = bar, blade = blade, spire = spire, model = model, scale = scale}
end

type Sculpt = typeof(sculpt(Instance.new("Model"), 1))

local function cinder(s: Sculpt, d: Design)
	local basalt = rgb(42, 29, 40)
	local iron = rgb(85, 45, 44)
	local brass = rgb(225, 120, 36)
	local hot = d.color
	local ember = d.glow
	-- Split diadem. The centre gem and paired tines read head-on during the roar.
	s.piece("Head", "Diadem", CFrame.new(0, 5.92, -4.57), v(1.92, 0.45, 0.63), basalt, metal)
	s.piece("Head", "DiademRim", CFrame.new(0, 5.87, -4.91), v(1.92, 0.10, 0.12), brass)
	s.piece("Head", "Sunstone", CFrame.new(0, 6.10, -4.97) * CFrame.Angles(0,0,math.pi/4), v(0.43,0.43,0.20), ember, neon)
	s.spire("Head", "Crown", v(0, 6.06, -4.55), v(0, 7.13, -4.17), 0.34, 0.56, brass, hot)
	for _, x in {-1, 1} do
		local a, b, tip = v(0.69*x,5.95,-4.48), v(1.29*x,6.56,-3.97), v(1.36*x,7.59,-3.76)
		s.bar("Head", "CrownRoot", a, b, 0.52, 0.56, iron)
		s.bar("Head", "MagmaBand", a:Lerp(b,0.51), a:Lerp(b,0.70), 0.56,0.61, hot,neon)
		s.spire("Head", "CrownHorn", b:Lerp(a,0.13), tip, 0.33,0.65, basalt,brass)
		s.spire("Head", "BrowSpur", v(0.36*x,6.00,-4.72),v(0.61*x,6.93,-4.72),0.22,0.36,brass,hot)
		s.blade("Head", "CheekGuard",v(0.87*x,4.91,-4.53),v(1.26*x,5.29,-3.18),0.28,0.68,iron,basalt)
		s.bar("Head", "Fissure",v(1.01*x,4.98,-4.50),v(1.33*x,5.24,-3.46),0.09,0.08,hot,neon)
		s.blade("Head", "Saber",v(0.53*x,4.64,-5.83),v(0.67*x,3.63,-5.64),0.16,0.31,rgb(255,241,179),brass)
		s.bar("Jaw","LavaVein",v(0.65*x,3.48,-5.66),v(0.68*x,4.14,-4.10),0.08,0.095,hot,neon)
		-- Segmented volcanic carapace with glowing vents between plates.
		for i=0,2 do
			local z = -2.4 + i*0.64
			local h = 4.49 - i*0.09
			local a0 = v(0.57*x,h,z)
			local b0 = v(1.20*x,h-0.80,z+0.14)
			s.bar("Body","Scoria",a0,b0,0.54,0.34,basalt)
			s.bar("Body","Vent",a0+v(0.10*x,0.09,0),b0+v(0.15*x,0.06,0),0.13,0.19,hot,neon)
		end
		local leg = if x<0 then "LegUpperL" else "LegUpperR"
		local thigh = v(1.39*x, 2.83, if x<0 then -0.52 else -0.15)
		s.piece(leg, "BasaltScale", CFrame.new(thigh)*CFrame.Angles(math.pi/4,0,0), v(0.19,0.92,0.92), basalt)
		s.piece(leg, "Brand", CFrame.new(thigh+v(0.11*x,0,0))*CFrame.Angles(math.pi/4,0,0), v(0.08,0.48,0.48), hot, neon)
		s.piece(leg, "BrandCore", CFrame.new(thigh+v(0.16*x,0,0))*CFrame.Angles(math.pi/4,0,0), v(0.06,0.22,0.22), ember, neon)
		s.blade("Body","Mantle",v(0.65*x,4.41,-2.19),v(1.96*x,5.32,-1.44),0.50,0.85,iron,basalt)
		s.blade("Tail3","TailBarb",v(0,4.0,5.05),v(0.65*x,4.14,6.04),0.27,0.50,iron,hot)
	end
	for i, point in {v(0,4.69,-2.51),v(0,4.66,-1.61),v(0,4.43,-0.71),v(0,4.14,0.17),v(0,4.03,1.15),v(0,3.92,1.96),v(0,3.88,2.80),v(0,3.92,3.63)} do
		local bone = if i<=4 then "Body" elseif i<=6 then "Tail1" else "Tail2"
		local size = (10-i)*0.14
		local high = point+v(0,size*1.30,size*0.63)
		s.bar(bone,"Caldera",point,point:Lerp(high,0.30),size*0.54,size*0.63,hot,neon)
		s.blade(bone,"Obsidian",point:Lerp(high,0.20),high,size*0.41,size*0.69,basalt,iron)
	end
	s.piece("Tail3","Ember",CFrame.new(0,4.05,5.43)*CFrame.Angles(0,0,math.pi/4),v(0.48,0.48,0.84),ember,neon)
end

local function frost(s: Sculpt, d: Design)
	local deep = rgb(27, 63, 135)
	local blue = rgb(59, 152, 219)
	local rim = rgb(174, 226, 255)
	local snow = rgb(224, 248, 255)
	local glow = d.glow
	-- Layered ice shards turn the sail into a broken, translucent-looking
	-- ridge. The alternating blue faces are opaque even in UI portraits.
	local function crystal(bone: string, a: Vector3, b: Vector3, width: number, depth: number)
		local shoulder = a:Lerp(b, 0.64)
		s.bar(bone, "Glacier", a, shoulder, width, depth, blue)
		s.spire(bone, "IceCap", shoulder:Lerp(a,0.04), b, width, depth, snow, rim)
		s.bar(bone, "IceCore", a:Lerp(b,0.12), a:Lerp(b,0.56), width*1.05, depth*0.18, glow, neon)
	end
	for i, height in {5.9, 7.2, 8.8, 10.3, 9.4, 8.0, 8.6, 6.7, 5.9, 5.5, 4.8, 4.4} do
		local z = -2.42 + (i-1)*0.88
		local bone = if i<=5 then "Body" elseif i<=8 then "Tail1" elseif i<=11 then "Tail2" else "Tail3"
		local base = if i<=7 then 4.06 else 3.49
		local wide = if i<=8 then 0.59 else 0.36
		local a = v(0, base, z)
		local b = v(0, height, z + (height-base)*0.28)
		crystal(bone,a,b,wide,0.83)
		if i>=3 and i<=6 then
			local side = if i%2==0 then 1 else -1
			local flare = if i<=4 then 1.84 else 1.12
			local crest = v(side*flare, height-0.45, b.Z)
			s.spire(bone,"Prism",a+v(0,0.14,0),crest,0.46,0.96,blue,rim)
		end
	end
	for _, x in {-1, 1} do
		-- Fanned fins on both cheeks and a high swept crest. Shorter lances
		-- hang below the eyes to frame the teeth when the mouth opens.
		s.blade("Head","Tiara",v(x*0.36,5.19,-5.62),v(x*1.53,6.84,-3.93),0.46,0.83,blue,rim)
		s.bar("Head","Aurora",v(x*0.56,5.45,-5.68),v(x*1.42,6.74,-4.20),0.14,0.15,glow,neon)
		for j=0,2 do
			s.blade("Head","Veil",v(x*0.48,5.00-j*0.20,-5.13),v(x*(1.92-j*0.16),5.55-j*0.98,-3.80+j*0.13),0.35,0.70,if j==1 then rim else blue,snow)
		end
		s.blade("Head","Icicle",v(x*0.57,4.61,-5.27),v(x*0.76,3.18,-5.09),0.19,0.40,rim,snow)
		s.blade("Head","IceFang",v(x*0.40,4.28,-9.91),v(x*0.59,3.21,-9.61),0.18,0.25,snow,blue)
		s.bar("Head","WinterBite",v(x*0.40,4.34,-6.08),v(x*0.40,4.34,-7.97),0.07,0.09,glow,neon)
		for i=0,2 do
			local a = v(x*0.86,4.01,-2.14+i*1.20)
			local b = v(x*(2.12-i*0.23),5.21+i*0.31,-0.64+i*1.33)
			s.blade("Body","Mantle",a,b,0.59,0.94,if i==1 then blue else rim,deep)
			s.bar("Body","ShoulderIce",a+v(x*0.21,0,0),a+v(x*0.44,-0.86,0.52),0.39,0.15,blue)
		end
		local arm = if x<0 then "ArmLowerL" else "ArmLowerR"
		s.blade(arm,"Vambrace",v(1.22*x,1.87,-3.71),v(1.77*x,3.03,-2.78),0.36,0.74,rim,blue)
		for i=0,2 do
			local bone = if i==0 then "Tail1" elseif i==1 then "Tail2" else "Tail3"
			local a = v((0.76-0.21*i)*x,3.57,2.25+2.64*i)
			s.bar(bone,"IceStripe",a,a+v(-0.11*x,-0.65,1.31),0.14,0.22,rim)
		end
		s.blade("Tail3","Fluke",v(0,3.20,7.92),v(x*0.96,3.44,9.77),0.29,1.07,rim,blue)
	end
	s.spire("Head","FrostCrest",v(0,5.09,-6.05),v(0,6.23,-5.50),0.31,0.64,snow,blue)
	s.piece("Head","Star",CFrame.new(0,5.14,-6.53)*CFrame.Angles(0,0,math.pi/4),v(0.32,0.32,0.29),glow,neon)
end

local function storm(s: Sculpt, d: Design)
	local indigo = rgb(47, 33, 91)
	local plum = rgb(111, 64, 172)
	local brass = rgb(224, 142, 40)
	local gold = rgb(255, 206, 83)
	local ivory = rgb(255, 241, 185)
	local bolt = d.glow
	-- A lightning-shaped crest with a split central rune and two forked
	-- brow lances. All elements turn with the actual ceratopsian skull.
	local crest = {v(0,5.02,-1.35),v(0.83,4.98,-1.38),v(1.58,4.61,-1.84),v(1.77,3.87,-2.48),v(1.45,3.46,-2.67)}
	for _, x in {-1, 1} do
		local mirror = v(x,1,1)
		for i=2,#crest do
			local a, b = crest[i-1]*mirror, crest[i]*mirror
			s.bar("Head","CrestRim",a,b,0.29,0.26,brass)
			local ray = v(x*(0.19*i),1.76-0.49*(i-2),0.50)
			s.spire("Head","StormRay",b,b+ray,0.38,0.66,plum,indigo)
			s.bar("Head","Conductor",b+v(0,0,-0.20),b+ray*0.80+v(0,0,-0.13),0.095,0.095,bolt,neon)
		end
		local a = v(0.63*x,3.55,-3.93)
		local b = v(1.24*x,4.14,-5.43)
		local c = v(1.12*x,4.20,-5.23)
		local tip = v(1.51*x,4.88,-6.70)
		s.bar("Head","BrowLance",a,b,0.39,0.41,brass,metal)
		s.bar("Head","Coil",a:Lerp(b,0.18),a:Lerp(b,0.30),0.48,0.50,indigo)
		s.bar("Head","GoldBand",a:Lerp(b,0.45),a:Lerp(b,0.58),0.45,0.47,bolt,neon)
		s.spire("Head","ThunderTip",c,tip,0.26,0.48,ivory,gold)
		s.blade("Head","Fork",a:Lerp(b,0.59),v(1.86*x,4.84,-5.05),0.20,0.36,gold,brass)
		s.blade("Head","CheekGuard",v(0.80*x,2.63,-3.37),v(x*1.85,2.59,-2.62),0.39,0.75,indigo,brass)
		s.bar("Head","Mask",v(x*0.73,3.35,-3.90),v(x*0.64,2.73,-4.83),0.17,0.18,brass)
		s.bar("Head","MaskTrim",v(x*0.64,2.73,-4.83),v(x*0.62,2.38,-5.38),0.14,0.12,bolt,neon)
		-- Dark plated mantle and two armoured forelimbs.
		for i=0,2 do
			local a0 = v(0.55*x,3.91,-0.90+i*0.95)
			local b0 = v(1.43*x,3.07,-0.56+i*0.95)
			s.bar("Body","Pauldron",a0,b0,0.91,0.42,if i==1 then plum else indigo)
			s.bar("Body","MantleTrim",a0+v(0,0,-0.34),b0+v(0,0,-0.34),0.11,0.48,gold)
		end
		local shin = if x<0 then "FrontLowerL" else "FrontLowerR"
		s.piece(shin,"Greave",CFrame.new(1.04*x,0.90,-1.61),v(0.70,0.65,0.73),indigo)
		for _, y in {0.65,1.15} do
			s.piece(shin,"Anklet",CFrame.new(1.04*x,y,-1.61),v(0.75,0.13,0.78),brass,metal)
		end
		s.blade("Tail3","Discharge",v(0,2.21,5.34),v(0.87*x,2.13,5.82),0.22,0.41,brass,gold)
	end
	s.spire("Head","NoseLance",v(0,2.93,-5.27),v(0,4.12,-5.84),0.34,0.52,ivory,brass)
	s.spire("Head","CentralRay",v(0,4.83,-1.47),v(0,7.00,-0.91),0.51,0.58,indigo,plum)
	local rune = {v(0.24,5.32,-1.39),v(-0.24,4.65,-2.19),v(0.24,4.66,-2.20),v(-0.19,3.94,-2.70)}
	for i=2,#rune do
		s.bar("Head","ThunderRune",rune[i-1],rune[i],0.14,0.13,bolt,neon)
	end
	s.piece("Tail3","Thunderstone",CFrame.new(0,2.19,5.40)*CFrame.Angles(0,0,math.pi/4),v(0.68,0.68,0.80),indigo)
	s.piece("Tail3","Conductor",CFrame.new(0,2.19,5.40)*CFrame.Angles(0,0,math.pi/4),v(0.72,0.72,0.17),bolt,neon)
end

local forms: {[string]: (Sculpt, Design) -> ()} = {
	SantaClausRex = function(s: Sculpt, _d: Design)
		SantaForm.paint(s.model, s.scale)
		SantaForm.sculpt(s.model, s.scale)
	end,
	KrampusDragon = function(s: Sculpt, _d: Design)
		KrampusForm.paint(s.model)
		KrampusForm.sculpt(s.model, s.scale)
	end,
	CinderKing = cinder, Frostveil = frost, Stormhorn = storm}

function Boss.build(id: string, length: number?): Model
	local design = Boss.info(id)
	local def = assert(Models.get(design.base))
	local scale = (length or 155) / def.size[3]
	local model = Builder.build(design.base, {
		animated = true, anchored = true, scale = scale, detail = "full", castShadow = true,
	})
	model.Name = id
	model:SetAttribute("RaidBossId", id)
	model:RemoveTag(Builder.Settings.tag)
	paint(model, id, design)
	forms[id](sculpt(model, scale), design)
	return model
end

return Boss
