--!nonstrict
local Look = {}
local ink = Color3.fromHex("0B0912")
Look.outline = Color3.fromHex("180F26")
local white = Color3.new(1,1,1)
-- 14.12.2026 (Wunsch des Nutzers): keine Lego-Noppen-Textur mehr, nirgends. true = wieder an.
local STUDS_ON = false
local studs = if STUDS_ON then "rbxassetid://125433956941261" else nil
local shade = "rbxasset://textures/ui/LuaApp/graphic/Auth/CharacterShadow.png"

function Look.tile(frame,alpha,pitch)
	if not STUDS_ON then return end
	local img = Instance.new("ImageLabel")
	img.Name = "Studs"
	img.BackgroundTransparency = 1
	img.Image = studs or ""
	img.ImageTransparency = alpha
	img.ScaleType = Enum.ScaleType.Tile
	img.TileSize = UDim2.fromOffset(pitch,pitch)
	img.Size = UDim2.fromScale(1,1)
	img.ZIndex = frame.ZIndex
	local corner = frame:FindFirstChildOfClass("UICorner")
	if corner then corner:Clone().Parent = img end
	img.Parent = frame
	return img
end

-- Die Innenkante folgt direkt den Rundungen der Fläche, ohne einen zweiten Rahmen.
function Look.rim(frame,transparency)
	local edge = Instance.new("UIStroke")
	edge.Name = "Bevel"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	edge.Thickness,edge.Color,edge.Transparency = 1.75,white,transparency
	edge.ZIndex = 2
	edge.Parent = frame
end

function Look.panel(f,top,bottom,radius)
	f.BackgroundColor3 = white
	local g = f:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	g.Rotation,g.Color,g.Parent = 90,ColorSequence.new(top,bottom),f
	local stroke = f:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color,stroke.Thickness,stroke.Parent = ink,2.5,f
	local corner = f:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius,corner.Parent = UDim.new(0,radius),f
	Look.tile(f,.60,66)
	Look.rim(f, .72)
end

function Look.type(label,thickness)
	label.Font = Enum.Font.FredokaOne
	label.TextStrokeTransparency = 1
	local border = label:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	border.Name = "TextOutline"
	border.LineJoinMode = Enum.LineJoinMode.Round
	border.Color,border.Thickness,border.Parent = ink,thickness,label
end

local function texture(part,face,period,alpha,content)
	if not content then return end
	local tile = Instance.new("Texture")
	tile.Name = "BattleTile"
	tile.Face,tile.Texture = face,content
	tile.StudsPerTileU,tile.StudsPerTileV = period,period
	tile.Transparency = alpha
	tile.Parent = part
	return tile
end

local faces = Enum.NormalId
-- Local, scoped to this fight. Leave weather changes made by the map controller alone.
function Look.arena(folder,age,private,bin)
	local lighting = game:GetService("Lighting")
	local air = lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		local density,haze = air.Density,air.Haze
		air.Density,air.Haze = math.min(density,.2),math.min(haze,.25)
		local appliedDensity,appliedHaze = air.Density,air.Haze
		bin.add(function()
			if not air.Parent then return end
			if air.Density==appliedDensity then air.Density=density end
			if air.Haze==appliedHaze then air.Haze=haze end
		end)
	end
	local grade = bin.add(Instance.new("ColorCorrectionEffect"))
	grade.Name = "BattleGrade"
	grade.Contrast,grade.Saturation = .065,.05
	if age=="Trias" then grade.TintColor=Color3.fromRGB(206,234,255) end
	grade.Parent = workspace.CurrentCamera
	local function decorate(part,face,period,alpha)
		local t = texture(part,face,period,alpha,studs)
		if t then bin.add(t) end
	end
	local map = workspace:FindFirstChild("MapNeu")
	local zone = map and map:FindFirstChild(age or "Trias")
	local stage = (private and workspace:FindFirstChild("PrivateArena")) or (zone and zone:FindFirstChild("Arena")) or folder
	for _,p in stage:GetDescendants() do
		if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block or p.Transparency>.4 or p:FindFirstChild("BattleTile") then continue end
		if p.Name=="Sand" or (p.Size.X>90 and p.Size.Z>90 and p.Size.Y<12) then
			decorate(p,faces.Top,14,.26)
		elseif p.Name=="WallPanel" or p.Name=="WallPillar" or p.Name=="GateDoor" or p.Name=="StandBody" then
			local front = p.Size.X>p.Size.Z
			decorate(p,if front then faces.Front else faces.Left,12,.36)
			decorate(p,if front then faces.Back else faces.Right,12,.36)
		elseif p.Name=="StandRow" or p.Name=="FloorEdge" then
			decorate(p,faces.Top,8,.32)
		end
	end
end

-- Blender export from tools/battle-look/eyes.py
local eyeParts = {
	{"Ink",0.0,0.0,-0.0,0.16,1.38,1.34},
	{"Iris",0.1,0.0,-0.0,0.09,1.12,1.08},
	{"Pupil",0.17,0.06,-0.08,0.08,0.94,0.72},
	{"Shine",0.23,0.36,-0.29,0.06,0.34,0.34},
	{"Glint",0.23,-0.13,0.13,0.06,0.14,0.14},
}
local function eyeDetails(eye,sign)
	local size = eye.Size.Y
	if size < .06 or eye.Size.X>size then return end
	local palette = { Ink=ink, Pupil=ink, Iris=eye.Color, Shine=white, Glint=white }
	for _,v in eyeParts do
		local part = Instance.new("Part")
		part.Name = "Eye"..v[1]
		part.Massless,part.CanCollide,part.CanTouch,part.CanQuery,part.CastShadow = true,false,false,false,false
		part.Color = palette[v[1]]
		part.Material = if part.Color==white then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Size = Vector3.new(v[5],v[6],v[7])*size
		part.CFrame = eye.CFrame*CFrame.new(sign*(eye.Size.X*.55+size*v[2]),v[3]*size,v[4]*size)
		local joint = Instance.new("WeldConstraint")
		joint.Part0,joint.Part1,joint.Parent = eye,part,part
		part.Parent = eye
	end
end

function Look.fighter(model,size,low)
	if not model:GetAttribute("StuddedDino") then
		local unit = math.clamp(size.Magnitude*.036,.32,1.25)
		local surfaces = {}
		for _,p in model:GetChildren() do
			if not p:IsA("Part") or p.Transparency>.1 then continue end
			if p.Name=="eyeR" or p.Name=="eyeL" then
				eyeDetails(p, if p.Name=="eyeR" then 1 else -1)
				continue
			end
			if p.Shape~=Enum.PartType.Block or p.Material==Enum.Material.Neon then continue end
			local x,y,z = p.Size.X,p.Size.Y,p.Size.Z
			local function face(id,w,h)
				if math.min(w,h) >= unit*.69 then table.insert(surfaces,{p,id,w*h}) end
			end
			face(faces.Top,x,z)
			face(faces.Right,z,y)
			face(faces.Left,z,y)
			face(faces.Front,x,y)
			face(faces.Back,x,y)
		end
		table.sort(surfaces,function(a,b) return a[3]>b[3] end)
		for i=1,math.min(#surfaces,if low then 54 else 135) do
			local v = surfaces[i]
			texture(v[1],v[2],unit*4,.18,studs)
		end
	end
	-- Contact shadow follows the root on the ground, independent of limb animation.
	if shade then
		local carrier = Instance.new("Part")
		carrier.Name = "Footprint"
		carrier.Size = Vector3.new(math.max(3,size.X*1.35),.02,size.Z*.82)
		carrier.Transparency,carrier.Anchored = 1,true
		carrier.CanCollide,carrier.CanTouch,carrier.CanQuery,carrier.CastShadow = false,false,false,false
		carrier.CFrame = model:GetPivot()+Vector3.yAxis*.06
		local decal = Instance.new("Decal")
		decal.Face,decal.Texture,decal.Parent = faces.Top,shade,carrier
		carrier.Parent = model
		return carrier
	end
end
return Look
