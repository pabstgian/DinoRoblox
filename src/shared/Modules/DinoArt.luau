--!nonstrict
-- Applied once, before the normal rigging and template cache in DinoBuilder.
local Art = {}
-- 14.12.2026 (Wunsch des Nutzers): keine Lego-Noppen-Textur mehr, nirgends. true = wieder an.
local STUDS_ON = false
local tile = "rbxassetid://125433956941261"

-- tools/game-dinos/faces.py exports {part, palette role, LOD, x,y,z, width,height,depth, pitch}.
-- BEGIN BLENDER
local faces = {
	Hunter = {
		{"sock","k",1,0.035,0,0,0.25,1.62,1.7,0},
		{"eye","am",1,0.19,0,0,0.135,1.28,1.36,0},
		{"pup","k",1,0.316,0.025,-0.06,0.13,1.102,0.833,0},
		{"shine","w",1,0.402,0.3499,-0.22,0.082,0.43,0.43,0},
		{"glint","w",2,0.401,-0.2106,0.13,0.08,0.166,0.166,0},
		{"lid","k",1,0.148,0.7355,0.02,0.34,0.23,1.84,-0.2443},
		{"ridge","gd",2,0.017,0.891,0.06,0.43,0.18,1.98,-0.2443},
		{"streak","gd",2,-0.05,0.052,1.07,0.34,0.34,1,-0.2967},
		{"streakTip","gl",2,-0.045,-0.35,1.12,0.345,0.15,0.5,-0.2967},
	},
	Scout = {
		{"sock","k",1,0.035,0,0,0.25,1.85,1.64,0},
		{"eye","am",1,0.19,0,0,0.135,1.462,1.312,0},
		{"pup","k",1,0.316,0.025,-0.06,0.13,1.258,0.8036,0},
		{"shine","w",1,0.402,0.3996,-0.22,0.082,0.43,0.43,0},
		{"glint","w",2,0.401,-0.2405,0.13,0.08,0.166,0.166,0},
		{"lid","k",1,0.148,0.8399,0.02,0.34,0.23,1.78,-0.1047},
		{"ridge","gd",2,0.017,1.018,0.06,0.43,0.18,1.92,-0.1047},
		{"flash","b",2,-0.05,0.062,1.02,0.34,0.25,0.72,-0.3491},
	},
	Gentle = {
		{"sock","k",1,0.035,0,0,0.25,1.9,1.72,0},
		{"eye","am",1,0.19,0,0,0.135,1.501,1.376,0},
		{"pup","k",1,0.316,0.025,-0.06,0.13,1.292,1.015,0},
		{"shine","w",1,0.402,0.4104,-0.22,0.082,0.43,0.43,0},
		{"glint","w",2,0.401,-0.247,0.13,0.08,0.166,0.166,0},
		{"lid","k",1,0.148,0.8626,0.02,0.34,0.23,1.86,0.08727},
		{"ridge","gd",2,0.017,1.045,0.06,0.43,0.18,2,0.08727},
		{"spot","b",2,-0.04,-0.43,0.99,0.31,0.23,0.245,0},
		{"dot","b",2,-0.045,-0.126,1.14,0.315,0.13,0.13,0},
	},
}
-- END BLENDER

-- Preserve each species' horns, crest and muzzle silhouette. Head and jaw share a
-- pivot during the rescale, then the stock Motor6Ds articulate them separately.
local families = {
	BigTheropod = {faces.Hunter, 1.16}, Raptor = {faces.Hunter, 1.24},
	MarineReptile = {faces.Hunter, 1.10}, Sprawler = {faces.Hunter, 1.10},
	Avian = {faces.Scout, 1.19}, Pterosaur = {faces.Scout, 1.12},
	Ceratopsian = {faces.Scout, 1.13}, Armored = {faces.Scout, 1.21},
	Sauropod = {faces.Gentle, 1.32}, Ornithopod = {faces.Gentle, 1.26},
}
local function enlarge(groups, joints, factor)
	local pivot = joints.Head.Position
	for _,joint in {"Head","Jaw"} do
		for _,p in groups[joint] or {} do
			local cf, s = p.CFrame, p.Size
			local halfY = .5*(math.abs(cf.RightVector.Y)*s.X + math.abs(cf.UpVector.Y)*s.Y + math.abs(cf.LookVector.Y)*s.Z)
			local drop = pivot.Y - (p.Position.Y - halfY)
			if drop > 0 then factor = math.min(factor, math.max(1, pivot.Y / drop)) end
		end
	end
	for _,joint in {"Head","Jaw"} do
		for _,p in groups[joint] or {} do
			p.Size *= factor
			p.CFrame += (p.Position-pivot)*(factor-1)
		end
	end
	if joints.Jaw then joints.Jaw += (joints.Jaw.Position-pivot)*(factor-1) end
end

local function face(model, head, design, low, setup)
	local eyes = {}
	for _,p in head do
		if p.Name=="eyeL" or p.Name=="eyeR" then
			eyes[string.sub(p.Name,-1)] = {p.CFrame,p.Size}
		end
	end
	if not eyes.L or not eyes.R then return end
	-- Remove the generic layers before attaching the new ones to the Head group.
	for i=#head,1,-1 do
		local p = head[i]
		local key = p.Name:sub(1,-2)
		if eyes[p.Name:sub(-1)] and (key=="eye" or key=="pup" or key=="shine" or key=="sock") then
			table.remove(head,i)
			p:Destroy()
		end
	end
	for side,eye in eyes do
		local sign = if side=="R" then 1 else -1
		local u = math.min(eye[2].Y, eye[2].Z)
		for _,v in design do
			if low and v[3]>1 then continue end
			local p = Instance.new("Part")
			setup(p)
			p.Name = v[1]..side
			p.CastShadow = false
			p.Size = Vector3.new(v[7],v[8],v[9])*u
			p.CFrame = eye[1]*CFrame.new(sign*v[4]*u,v[5]*u,v[6]*u)*CFrame.Angles(v[10],0,0)
			p:SetAttribute("Role",v[2])
			if v[2]=="k" or v[2]=="w" then
				-- Pupils and glints stay readable even on Shadow and Rainbow.
				p:SetAttribute("FaceInk",true)
				p.Color = if v[2]=="k" then Color3.fromHex("130E20") else Color3.new(1,1,1)
				p.Material = if v[2]=="k" then Enum.Material.SmoothPlastic else Enum.Material.Neon
			end
			p.Parent = model
			table.insert(head,p)
		end
	end
end

local id = Enum.NormalId
local skin = {g=true,gl=true,gd=true,gdd=true,b=true,bd=true}
local function surface(model, groups, unit, low)
	local candidates = {}
	for joint,list in groups do
		local bias = if joint=="Head" then 2.8 elseif joint=="Body" then 1.3 else 1
		for _,p in list do
			if not p:IsA("Part") or not skin[p:GetAttribute("Role")] or p.Material==Enum.Material.Neon then continue end
			local s = p.Size
			local function add(side,w,h)
				if math.min(w,h)<unit*.76 then return end
				table.insert(candidates, {p,side,w*h*bias})
			end
			add(id.Left,s.Z,s.Y)
			add(id.Right,s.Z,s.Y)
			add(id.Top,s.X,s.Z)
			add(id.Front,s.X,s.Y)
			if not low then add(id.Back,s.X,s.Y) end
		end
	end
	table.sort(candidates,function(a,b) return a[3]>b[3] end)
	for i=1,(if STUDS_ON then math.min(#candidates, if low then 28 else 104) else 0) do
		local v=candidates[i]
		local t=Instance.new("Texture")
		t.Name="DinoStuds"
		t.Texture=tile
		t.Face=v[2]
		t.StudsPerTileU,t.StudsPerTileV=unit*4,unit*4
		t.Transparency=.26
		t.Parent=v[1]
	end
	model:SetAttribute("StuddedDino",true)
end

function Art.finish(model,groups,joints,def,scale,low,setup)
	local family = families[def.bodyPlan] or {faces.Scout,1.12}
	if groups.Head and joints.Head then
		enlarge(groups,joints,family[2])
	end
	local unit = math.clamp(Vector3.new(def.size[1],def.size[2],def.size[3]).Magnitude*.03,.16,.69)*scale
	surface(model,groups,unit,low)
	if groups.Head then face(model,groups.Head,family[1],low,setup) end
end

-- Keep natural markings while separating the bright cheek, midtone and shadow
-- roles in small previews. Special variants supply their own palettes.
function Art.color(role, base)
	if not skin[role] then return base end
	local h,s,v = base:ToHSV()
	local shade = if role=="gl" then .125 elseif role=="g" then .07 elseif role=="gdd" then -.035 else .018
	return Color3.fromHSV(h,math.min(1,s*1.19),math.clamp(v+shade,0,1))
end

return Art
