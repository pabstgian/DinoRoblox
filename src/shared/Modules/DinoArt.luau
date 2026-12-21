--!nonstrict
-- Applied once, before the normal rigging and template cache in DinoBuilder.
local Art = {}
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
	BigTheropod = {faces.Hunter, 1.09}, Raptor = {faces.Hunter, 1.13},
	MarineReptile = {faces.Hunter, 1.06}, Sprawler = {faces.Hunter, 1.08},
	Avian = {faces.Scout, 1.12}, Pterosaur = {faces.Scout, 1.06},
	Ceratopsian = {faces.Scout, 1.06}, Armored = {faces.Scout, 1.12},
	Sauropod = {faces.Gentle, 1.16}, Ornithopod = {faces.Gentle, 1.13},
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

-- Keep both eye anchors even on the ten hybrids that export them at detail 2.
-- The replacement sockets, pupils and catchlights are built directly on the Head rig.
function Art.include(name, joint, lod, low)
	if joint == "Head" then
		if name == "eyeL" or name == "eyeR" then return true end
		if name:match("^sock[LR]$") or name:match("^pup[LR]$") or name:match("^shine[LR]$") then return false end
		if low and (name:match("^nos[LR]$") or name:match("^ut[LR][25]$")) then return true end
	end
	return not low or lod <= 1
end

-- These primates have a flat, forward-facing eye plane below their brow.
local forwardEyes = {Gigantopithecus=true, Frostgar=true, Procopithecus=true, Stygipithecus=true}
local function face(model, head, design, low, setup)
	local eyes = {}
	for _,p in head do
		if p.Name=="eyeL" or p.Name=="eyeR" then
			eyes[string.sub(p.Name,-1)] = {p.CFrame,p.Size}
		end
	end
	if not eyes.L or not eyes.R then return end
	for i=#head,1,-1 do
		local p = head[i]
		if p.Name == "eyeL" or p.Name == "eyeR" then
			table.remove(head,i)
			p:Destroy()
		end
	end
	local mask = forwardEyes[model.Name] and model:FindFirstChild("face")
	for side,eye in eyes do
		local sign = if side=="R" then 1 else -1
		-- Thick sockets sit into the skull even on the small, very broad hybrid heads.
		local u = math.min(eye[2].Y, eye[2].Z)
		local pad = math.max(0, eye[2].X * .45 - u * .13)
		local frame = eye[1]
		if mask then
			pad = 0
			local offset = mask.CFrame:PointToObjectSpace(frame.Position)
			frame = mask.CFrame * CFrame.new(sign*mask.Size.X*.285, offset.Y, -mask.Size.Z*.5)
				* CFrame.Angles(0, sign*math.pi/2, 0)
		end
		for _,v in design do
			if low and v[3]>1 then continue end
			local p = Instance.new("Part")
			setup(p)
			p.Name = v[1]..side
			p.CastShadow = false
			local anchor = v[1] == "sock"
			local width = if anchor then v[7]*u + pad*2 else v[7]*u
			p.Size = Vector3.new(width,v[8]*u,v[9]*u)
			p.CFrame = frame*CFrame.new(sign*(v[4]*u+pad),v[5]*u,v[6]*u)*CFrame.Angles(v[10],0,0)
			p:SetAttribute("Role",v[2])
			p.Material = Enum.Material.SmoothPlastic
			if v[2]=="k" or v[2]=="w" then
				-- Pupils and glints stay readable even on Shadow and Rainbow.
				p:SetAttribute("FaceInk",true)
				p.Color = if v[2]=="k" then Color3.fromHex("130E20") else Color3.new(1,1,1)
				p.Material = Enum.Material.SmoothPlastic
			end
			p.Parent = model
			table.insert(head,p)
		end
	end
end

-- Fitted enamel-scale markings. Coordinates are fractions of the carrier block
-- in its own frame, never world offsets, so the marks move with the existing rig.
-- Each row is {palette, y, z, height, length, lean}. A pair of marks per side
-- survives at companion distance, the tiny third mark is for close-ups only.
local slashes = {
	{"gd", .09, .16, .59, .112, -24},
	{"gd", .18, -.045, .40, .087, -24},
	{"gl", .24, -.22, .26, .069, -24},
}
local scales = {
	{"gd", .16, .12, .28, .21, 0},
	{"gl", -.081, -.09, .18, .134, 0},
	{"gd", .185, -.185, .126, .096, 0},
}
local fins = {
	{"gl", .12, .15, .42, .143, -19},
	{"gd", .01, -.1, .57, .107, -19},
	{"gl", -.14, -.31, .17, .085, -19},
}

local function markings(model, groups, family, low, setup)
	local pattern = if family == faces.Hunter then slashes elseif family == faces.Gentle then scales else fins
	local function paint(group, base, side)
		local size = base.Size
		local depth = math.min(size.X, size.Y, size.Z) * .048
		for i,mark in pattern do
			if low and i == 3 then break end
			local piece = Instance.new("Part")
			setup(piece)
			piece.Name = "Scute"..(if side == 1 then "R" else "L")..i
			piece.Size = Vector3.new(depth, size.Y*mark[4], size.Z*mark[5])
			piece.CFrame = base.CFrame * CFrame.new(side*(size.X*.5+depth*.12), size.Y*mark[2], size.Z*mark[3])
				* CFrame.Angles(math.rad(mark[6]),0,0)
			piece.CastShadow = false
			piece.Material = Enum.Material.SmoothPlastic
			piece:SetAttribute("Role",mark[1])
			piece.Parent = model
			table.insert(group, piece)
		end
	end
	local hips = {}
	for _,side in {"L","R"} do
		local group = groups["LegUpper"..side]
		if not group then continue end
		for _,p in group do
			if p.Name == "thighU"..side and p.CFrame.RightVector.X > .88 then
				hips[side] = p
				break
			end
		end
	end
	if hips.L and hips.R then
		paint(groups.LegUpperL, hips.L, -1)
		paint(groups.LegUpperR, hips.R, 1)
	elseif groups.Body then
		-- Aquatic families use the widest spinal block. Ice-age mammals
		-- have a ribcage block and already carry thigh fur/haunch details.
		local widest
		for _,p in groups.Body do
			if (p.Name == "ribs" or p.Name:match("^s%d+$")) and (not widest or widest.Size.X < p.Size.X) then
				widest = p
			end
		end
		if widest then
			paint(groups.Body, widest, -1)
			paint(groups.Body, widest, 1)
		end
	end
end

function Art.finish(model,groups,joints,def,low,setup,keepFace)
	local family = families[def.bodyPlan] or {faces.Scout,1.08}
	if groups.Head and joints.Head then
		enlarge(groups,joints,family[2])
		face(model,groups.Head,family[1],low and not keepFace,setup)
		-- Legacy BattleLook checks this flag before attaching duplicate eyes.
		model:SetAttribute("StuddedDino",true)
	end
	markings(model, groups, family[1], low, setup)
end

-- Lift lit faces, deepen the stripes and cool the shadowed edges. Keep the
-- original hue per species and leave ash/ivory designs close to neutral.
local skin = {g=true,gl=true,gd=true,gdd=true,b=true,bd=true,am=true}
local ink = Color3.fromHex("221441")
function Art.color(role, base)
	if not skin[role] then return base end
	local h,s,v = base:ToHSV()
	if role == "am" then return Color3.fromHSV(h,math.min(1,s*1.13),math.max(v,.94)) end
	local lift = if role=="gl" then .115 elseif role=="g" then .085 elseif role=="b" then .047 else .018
	local c = Color3.fromHSV(h,math.min(1,s*1.24),math.min(1,v+lift))
	if role=="gd" or role=="gdd" or role=="bd" then
		return c:Lerp(ink, if role=="gdd" then .23 else .12)
	end
	return c
end

return Art
