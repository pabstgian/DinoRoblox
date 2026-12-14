--!nonstrict
-- Geometry generated from tools/game-eggs/build.py. Keep the top and base pivots
-- on the fracture plane so a reveal can split them without any position jump.
local Eggs = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Eggs"))
local EggModel = {}
-- 14.12.2026 (Wunsch des Nutzers): keine Lego-Noppen-Textur mehr, nirgends. true = wieder an.
local STUDS_ON = false
local studs = "rbxassetid://125433956941261"
local white = Color3.new(1,1,1)
local gems = {Trias="FF7926",Jura="34DF83",Kreide="FF442A",Eiszeit="57DDFF"}
local faces = {f=Enum.NormalId.Front,b=Enum.NormalId.Back,t=Enum.NormalId.Top,
	l=Enum.NormalId.Left,r=Enum.NormalId.Right}
-- BEGIN BLENDER EXPORT
local pieces = {
	Shell = {
		{"Shade",0,-1.87,0,1.1232,0.26,1.56,0,"fbt"},
		{"Shade",-0.6708,-1.87,0,0.2184,0.26,1.1232,0,"ltr"},
		{"Shade",0.6708,-1.87,0,0.2184,0.26,1.1232,0,"rlt"},
		{"Shade",0,-1.555,0,1.6848,0.37,2.34,0,"fbt"},
		{"Shade",-1.0062,-1.555,0,0.3276,0.37,1.6848,0,"ltr"},
		{"Shade",1.0062,-1.555,0,0.3276,0.37,1.6848,0,"rlt"},
		{"Mid",0,-1.17,0,2.1312,0.4,2.96,0,"fbt"},
		{"Mid",-1.2728,-1.17,0,0.4144,0.4,2.1312,0,"ltr"},
		{"Mid",1.2728,-1.17,0,0.4144,0.4,2.1312,0,"rlt"},
		{"Shell",0,-0.485,0,2.4192,0.97,3.36,0,"fbt"},
		{"Shell",-1.4448,-0.485,0,0.4704,0.97,2.4192,0,"ltr"},
		{"Shell",1.4448,-0.485,0,0.4704,0.97,2.4192,0,"rlt"},
		{"Shell",0,0.39,0,2.3112,0.78,3.21,0,"fbt"},
		{"Shell",-1.3803,0.39,0,0.4494,0.78,2.3112,0,"ltr"},
		{"Shell",1.3803,0.39,0,0.4494,0.78,2.3112,0,"rlt"},
		{"Light",0,1.005,0,2.0016,0.45,2.78,0,"fbt"},
		{"Light",-1.1954,1.005,0,0.3892,0.45,2.0016,0,"ltr"},
		{"Light",1.1954,1.005,0,0.3892,0.45,2.0016,0,"rlt"},
		{"Light",0,1.395,0,1.5624,0.33,2.17,0,"fbt"},
		{"Light",-0.9331,1.395,0,0.3038,0.33,1.5624,0,"ltr"},
		{"Light",0.9331,1.395,0,0.3038,0.33,1.5624,0,"rlt"},
		{"Tip",0,1.67,0,1.0368,0.22,1.44,0,"fbt"},
		{"Tip",-0.6192,1.67,0,0.2016,0.22,1.0368,0,"ltr"},
		{"Tip",0.6192,1.67,0,0.2016,0.22,1.0368,0,"rlt"},
		{"Accent",-0.74,0.32,-1.638,0.48,0.42,0.08,0,""},
		{"Accent",0.88,0.61,-1.638,0.285,0.28,0.08,0,""},
		{"Glint",-0.63,1.055,-1.42,0.32,0.18,0.08,0,""},
		{"Glint",-0.36,1.12,-1.42,0.12,0.12,0.08,0,""},
		{"Accent",0.43,0.41,1.64,0.63,0.51,0.09,0,""},
		{"Accent",-0.64,-0.54,1.72,0.56,0.62,0.09,0,""},
		{"Accent",0.09,-0.25,1.72,0.29,0.29,0.09,0,""},
		{"Accent",-1.706,-0.52,-0.55,0.08,0.38,0.37,0,""},
		{"Accent",-1.631,0.48,0.63,0.08,0.39,0.46,0,""},
		{"Accent",1.706,-0.52,-0.55,0.08,0.38,0.37,0,""},
		{"Accent",1.631,0.48,0.63,0.08,0.39,0.46,0,""},
	},
	Trias = {
		{"Rim",-0.63,1.71,0,0.46,0.38,0.52,17,""},
		{"Ivory",-0.74,1.96,0,0.31,0.44,0.37,25,""},
		{"Ivory",-0.86,2.18,0,0.19,0.21,0.25,32,""},
		{"Rim",0.63,1.71,0,0.46,0.38,0.52,-17,""},
		{"Ivory",0.74,1.96,0,0.31,0.44,0.37,-25,""},
		{"Ivory",0.86,2.18,0,0.19,0.21,0.25,-32,""},
	},
	Slot1 = {
		{"Accent",-0.71,-0.53,-1.72,0.46,0.42,0.105,0,""},
		{"Accent",0.71,-0.53,-1.72,0.46,0.42,0.105,0,""},
		{"Accent",0,-0.29,-1.72,0.28,0.26,0.105,0,""},
	},
	Slot2 = {
		{"Accent",-0.43,-0.45,-1.72,0.99,0.29,0.1,-23,""},
		{"Accent",0.43,-0.45,-1.72,0.99,0.29,0.1,23,""},
		{"Rim",0,-0.73,-1.72,0.23,0.23,0.11,45,""},
	},
	Slot3 = {
		{"Accent",-0.48,-0.51,-1.73,0.24,0.57,0.12,-20,""},
		{"Accent",0,-0.51,-1.73,0.24,0.73,0.12,-20,""},
		{"Accent",0.48,-0.51,-1.73,0.24,0.57,0.12,-20,""},
	},
	Slot4 = {
		{"Accent",-0.26,-0.43,-1.73,0.45,0.4,0.12,45,""},
		{"Accent",0.26,-0.43,-1.73,0.45,0.4,0.12,45,""},
		{"Accent",0,-0.56,-1.73,0.55,0.55,0.12,45,""},
		{"Gem",-0.05,-0.48,-1.81,0.24,0.24,0.08,45,""},
	},
	Slot5 = {
		{"Rim",0,-0.495,-1.71,0.68,0.68,0.105,45,""},
		{"Gem",0,-0.495,-1.79,0.49,0.49,0.13,45,""},
		{"Glint",-0.09,-0.4,-1.86,0.14,0.14,0.04,45,""},
		{"Accent",-0.82,-0.48,-1.71,0.33,0.33,0.12,45,""},
		{"Accent",0.82,-0.48,-1.71,0.33,0.33,0.12,45,""},
	},
	Band = {
		{"Rim",0,0.097,0,2.38,0.194,3.32,0,""},
		{"Rim",-1.423,0.097,0,0.47,0.194,2.39,0,""},
		{"Rim",1.423,0.097,0,0.47,0.194,2.39,0,""},
	},
	Slot6 = {
		{"Accent",-0.45,-0.52,-1.71,0.94,0.25,0.12,-24,""},
		{"Rim",-0.73,-0.69,-1.72,0.59,0.17,0.1,-24,""},
		{"Accent",0.45,-0.52,-1.71,0.94,0.25,0.12,24,""},
		{"Rim",0.73,-0.69,-1.72,0.59,0.17,0.1,24,""},
		{"Gem",0,-0.36,-1.78,0.39,0.39,0.18,45,""},
	},
	Crown = {
		{"Rim",0,1.77,0,1.95,0.24,1.51,0,""},
		{"Gold",0,1.93,0,1.98,0.22,1.56,0,""},
		{"Gold",-0.81,2.08,0,0.34,0.41,0.49,13,""},
		{"Ivory",-0.85,2.26,0,0.22,0.22,0.25,45,""},
		{"Gold",0,2.08,0,0.34,0.54,0.49,0,""},
		{"Ivory",0,2.32,0,0.22,0.22,0.25,45,""},
		{"Gold",0.81,2.08,0,0.34,0.41,0.49,-13,""},
		{"Ivory",0.85,2.26,0,0.22,0.22,0.25,45,""},
		{"Gem",0,1.94,-0.81,0.35,0.35,0.15,45,""},
	},
	Slot7 = {
		{"Rim",0,-0.46,-1.71,0.76,0.76,0.11,45,""},
		{"Gem",0,-0.46,-1.83,0.56,0.56,0.15,45,""},
		{"Glint",-0.105,-0.35,-1.92,0.19,0.19,0.04,45,""},
		{"Ivory",-0.84,-0.42,-1.71,0.33,0.33,0.13,45,""},
		{"Gem",-1.69,0.32,-0.2,0.17,0.49,0.43,0,""},
		{"Ivory",0.84,-0.42,-1.71,0.33,0.33,0.13,45,""},
		{"Gem",1.69,0.32,-0.2,0.17,0.49,0.43,0,""},
	},
	Jura = {
		{"Rim",0,1.83,0,0.32,0.46,0.34,0,""},
		{"Accent",-0.45,1.97,0,0.83,0.33,0.52,-24,""},
		{"Gem",-0.85,2.16,0,0.27,0.23,0.35,-24,""},
		{"Glint",-0.48,2.03,-0.27,0.48,0.055,0.04,-24,""},
		{"Accent",0.45,1.97,0,0.83,0.33,0.52,24,""},
		{"Gem",0.85,2.16,0,0.27,0.23,0.35,24,""},
		{"Glint",0.48,2.03,-0.27,0.48,0.055,0.04,24,""},
	},
	Kreide = {
		{"Rim",-0.5,1.8,0,0.44,0.47,0.53,19,""},
		{"Gem",-0.58,1.95,0,0.31,0.39,0.37,19,""},
		{"Glint",-0.645,2.03,-0.19,0.08,0.12,0.04,19,""},
		{"Rim",0,1.8,0,0.44,0.47,0.53,0,""},
		{"Gem",0,2.03,0,0.31,0.63,0.37,0,""},
		{"Glint",-0.065,2.11,-0.19,0.08,0.23,0.04,0,""},
		{"Rim",0.5,1.8,0,0.44,0.47,0.53,-19,""},
		{"Gem",0.58,1.95,0,0.31,0.39,0.37,-19,""},
		{"Glint",0.515,2.03,-0.19,0.08,0.12,0.04,-19,""},
	},
	Eiszeit = {
		{"Accent",-0.62,1.81,0,0.36,0.57,0.38,33,""},
		{"Ivory",-0.76,2.03,0,0.29,0.26,0.29,33,""},
		{"Accent",0.62,1.81,0,0.36,0.57,0.38,-33,""},
		{"Ivory",0.76,2.03,0,0.29,0.26,0.29,-33,""},
		{"Gem",0,1.93,0,0.46,0.64,0.45,0,""},
		{"Ivory",0,2.22,0,0.34,0.34,0.32,45,""},
		{"Glint",-0.12,2.015,-0.237,0.095,0.37,0.046,0,""},
	},
}
-- END BLENDER EXPORT

local function paint(egg)
	local base,accent = egg.color,egg.accent
	return {
		Shell=base, Mid=base:Lerp(Color3.new(),.09), Shade=base:Lerp(Color3.new(),.24),
		Light=base:Lerp(white,.16), Tip=base:Lerp(white,.32), Accent=accent,
		Rim=if egg.slot==7 then Color3.fromHex("DD8100") else accent:Lerp(Color3.fromHex("271635"),.43),
		Gem=Color3.fromHex(gems[egg.age] or gems.Trias), Glint=white,
		Ivory=if egg.age=="Eiszeit" then white else Color3.fromHex("FFF1BC"),
		Gold=Color3.fromHex("FFCE2E"),
	}
end

local function tile(part, face)
	if not STUDS_ON then return end
	local texture = Instance.new("Texture")
	texture.Name = "Studs"
	texture.Texture, texture.Face = studs, faces[face]
	texture.StudsPerTileU,texture.StudsPerTileV = 1.04,1.04
	texture.Transparency = .21
	texture.Parent = part
end

-- Default is the full reveal. The other contexts spend fewer textures on small faces.
function EggModel.build(eggId: string?, context: string?): Model
	local egg = Eggs.get(eggId or "Trias_1") or Eggs.get("Trias_1")
	local palette = paint(egg)
	local model = Instance.new("Model")
	model.Name = "Egg_"..egg.id
	local top,bottom = Instance.new("Model"),Instance.new("Model")
	top.Name,bottom.Name = "Top","Bottom"
	top.Parent,bottom.Parent = model,model
	local function add(key)
		for _,row in pieces[key] do
			local part = Instance.new("Part")
			local role,x,y,z,w,h,d,angle,mask = table.unpack(row)
			part.Name = role
			part.Anchored,part.CanCollide,part.CanQuery,part.CanTouch = true,false,false,false
			part.CastShadow = context=="World" and w>1
			part.Size = Vector3.new(w,h,d)
			part.CFrame = CFrame.new(x,y,z)*CFrame.Angles(0,0,math.rad(angle))
			part.Material = Enum.Material.SmoothPlastic
			part.Color = palette[role]
			if context=="World" then
				local c = part.Color
				local grey = .085+.53*(c.R*.299+c.G*.587+c.B*.114)
				part:SetAttribute("OpenColor",c)
				part:SetAttribute("LockedColor",Color3.new(grey,grey,grey):Lerp(c,.48))
			end
			if mask~="" then
				if context=="World" then
					if h>=.31 then
						tile(part,mask:sub(1,1))
						if x==0 then tile(part,"b") end
					end
				elseif context=="Icon" then
					if x==0 and h>.3 then tile(part,"f") end
				else
					for face in mask:gmatch(".") do tile(part,face) end
				end
			end
			part.Parent = if y>0 then top else bottom
		end
	end
	add("Shell")
	add(if egg.slot==7 then "Crown" else egg.age)
	add("Slot"..egg.slot)
	if egg.slot>=5 then add("Band") end
	top.WorldPivot,bottom.WorldPivot,model.WorldPivot = CFrame.identity,CFrame.identity,CFrame.identity
	return model
end

function EggModel.mount(parent: GuiObject, eggId: string?, zIndex: number?): ViewportFrame
	local old = parent:FindFirstChild("EggPortrait")
	if old then old:Destroy() end
	local frame = Instance.new("ViewportFrame")
	frame.Name = "EggPortrait"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(.5,.5)
	frame.Position,frame.Size = UDim2.fromScale(.5,.48),UDim2.fromScale(.96,.96)
	frame.ZIndex = zIndex or parent.ZIndex+1
	frame.LightDirection = Vector3.new(-.47,-.72,.6)
	frame.Ambient = Color3.fromRGB(185,183,199)
	frame.LightColor = Color3.fromRGB(255,247,225)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 27
	camera.CFrame = CFrame.lookAt(Vector3.new(-3.8,2.36,-9.7),Vector3.new(0,.12,0))
	camera.Parent = frame
	frame.CurrentCamera = camera
	EggModel.build(eggId,"Icon").Parent = frame
	frame.Parent = parent
	return frame
end

return EggModel
