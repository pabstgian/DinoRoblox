--!strict
-- Pigment and the most visible textured surfaces are applied once per rest-pose
-- template, before DinoBuilder renames carriers, animates, or scales the model.
local Art = require(script.Parent.DinoArt)
local Pigment = require(script.Parent.DinoPigment)
local Tile = require(script.Parent.DinoSkinTile)
local Faces = require(script.Parent.DinoSkinFaces)

local Skin = {}
type Groups = { [string]: {BasePart} }
type Parts = { [string]: BasePart }

local skinRoles: {[string]: boolean} = {g=true, gl=true, gd=true, gdd=true, b=true, bd=true}
local samples: {[string]: number} = {Carnotaurus=1.44, Mussaurus=.66, Brachiosaurus=1.18, Triceratops=1.77}
local repeats: {[string]: number} = {Scales=1, Hide=1, Armor=.95, Horn=.65, Belly=1.2, Fur=1.15}
local opacity: {[string]: number} = {Scales=1, Hide=.8, Armor=.85, Horn=.76, Belly=.86, Fur=.98}
local tiles = {"Scales", "Hide", "Armor", "Horn", "Belly", "Fur"}
local normal = Enum.NormalId
local sides = {normal.Left, normal.Right, normal.Top, normal.Bottom, normal.Front, normal.Back}
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local codes: {[number]: number} = {}
for i=1,#alphabet do codes[string.byte(alphabet,i)] = i-1 end

local function repeatFor(id: string, groups: Groups, scale: number): number
	if samples[id] then return samples[id] * scale end
	local width = 0
	for _, part in groups.Body or {} do
		if part.Name == "ribs" or part.Name:match("^s%d+$") then width = math.max(width, part.Size.X) end
	end
	return math.clamp(width * .82, .65 * scale, 1.90 * scale)
end

local function paint(part: BasePart, tile: string, mask: number, base: number, budget: number): number
	if mask == 0 then return budget end
	local size = part.Size
	local middle = math.clamp(size.Y, math.min(size.X,size.Z), math.max(size.X,size.Z))
	local period = base * repeats[tile] * math.clamp(1.5*middle/base,.37,1)
	local strength = opacity[tile] * (if middle < .129999*base then .84 else 1)
	local image = Tile.get(tile)
	for i, side in sides do
		if not bit32.btest(mask,bit32.lshift(1,i-1)) then continue end
		local layer = Instance.new("Texture")
		layer.Name = "DinoScales"
		layer.ColorMapContent = image
		layer.Face = side
		layer.StudsPerTileU = period
		layer.StudsPerTileV = period
		layer.Transparency = 1-strength
		layer.Parent = part
		budget -= 1
		if budget == 0 then break end
	end
	return budget
end

-- Offline depth tests rank visible surfaces from multiple angles. Decode only
-- this creature's compact plan. A second pass fills holes left by omitted LOD
-- parts using the next visible faces, without duplicating the first pass.
local function applyPlan(plan: string, parts: Parts, base: number, low: boolean)
	local budget = if low then 65 else 165
	for pass=1,(if low then 2 else 1) do
		for i=1,#plan,5 do
			local a,b,c,d,e = string.byte(plan,i,i+4)
			local packed = (codes[a]*64 + codes[b])*64 + codes[c]
			local name = Faces.names[bit32.rshift(packed,3)+1]
			local part = parts[name]
			if not part then continue end
			local tile = tiles[bit32.band(packed,7)+1]
			local mask = if not low then codes[d] elseif pass == 1 then codes[e] else bit32.bxor(codes[d],codes[e])
			budget = paint(part,tile,mask,base,budget)
			if budget == 0 then return end
		end
	end
end

function Skin.includes(id: string): boolean
	return Faces.plans[id] ~= nil
end

function Skin.finish(def: any, groups: Groups, low: boolean, scale: number)
	local plan = Faces.plans[def.id]
	if not plan then return end
	local base = repeatFor(def.id, groups, scale)
	local height = def.size[2] * scale
	local parts: Parts = {}
	for _, group in groups do
		for _, part in group do
			if part:GetAttribute("FaceInk") or part.Material == Enum.Material.Neon then continue end
			parts[part.Name] = part
			local role = part:GetAttribute("Role")
			if type(role) ~= "string" or not skinRoles[role] then continue end
			local rgb = def.palette[role]
			if not rgb then continue end
			local original = Art.color(role,Color3.new(rgb[1],rgb[2],rgb[3]))
			local color = Pigment.color(def.id,part.Name,role,original,math.clamp(part.Position.Y/height,0,1))
			-- Preserve the original pigment for a later reset after variant swaps.
			if color ~= original then part:SetAttribute("SkinColor",color) end
		end
	end
	applyPlan(plan,parts,base,low)
end

return Skin
