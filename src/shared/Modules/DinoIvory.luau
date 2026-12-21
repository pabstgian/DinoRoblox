--!strict
-- Polished keratin and enamel use the existing geometry. Even the small
-- corner wedges in low detail get a finish without adding faces or emitters.
local Ivory = {}

local function words(list: string): {[string]: boolean}
	local out = {}
	for word in list:gmatch("%S+") do out[word] = true end
	return out
end
local teeth = words([[
	ut utf lt ltf peg lpeg fang inc lfang bt lbt rf lrf saw sawl fangj incu pt
	can lcan saber lsaber canu molu molar jfang linc utip ltip saberm sabert
	uo lo rfang rfangj pfang zt zp zl banana lbanana plfang st lst rt rlt jinc headtooth
]])
local claws = words([[
	claw wclaw halluxc thumbc thumbct dew nail fnail fclaw kclaw hclaw hclawt sickl
	sicklt scythe scythet tclaw sickle mclaw fsickf fsickft fsickb fsickbt fclawt
	hcl talon talont racl scythb scythbt pclaw pclawt clf clb kr fkr knk
]])
local hornParts = words("bull bullc bullt tusk tusktip tbase abeam tfront tback tfray bez")
local antlers = words("Megaloceros Tarboceros Kosmoceros")
local tines = words("palm palmin rose ttip")
local litTrim = words("hornseam hornglint horntipband")

local upper, lower, horn, tip, claw = 1, 2, 3, 4, 5
local shine = {0.13, 0.13, 0.11, 0.16, 0.08}
local cool = Color3.fromRGB(228, 244, 255)
local warm = Color3.fromRGB(255, 231, 191)
local white = Color3.fromRGB(255, 254, 248)
local stems: {[string]: string} = {}

-- Use original names before joint carriers are renamed. Never rely on the
-- white palette role alone, since it also supplies eye highlights.
function Ivory.mark(part: BasePart, id: string, role: string, joint: string)
	if part.Material == Enum.Material.Neon then return end
	local name = part.Name
	local stem = stems[name]
	if not stem then
		stem = name:gsub("[LR_0-9]", ""):lower()
		stems[name] = stem
	end
	local kind
	if teeth[stem] then
		kind = if joint == "Jaw" then lower else upper
	elseif claws[stem] or (stem == "fin" and role == "w") then
		kind = claw
	elseif hornParts[stem] or (stem:find("horn", 1, true) and not litTrim[stem])
		or stem:match("^[lp]?beak") or stem:match("^antler")
		or (antlers[id] and tines[stem]) or (id == "Megaloceros" and stem == "brow") then
		kind = if stem:match("t$") or stem:match("tip$") then tip else horn
	end
	if kind then part:SetAttribute("IvoryFinish", kind) end
end

-- Start from the current palette each time. Neutral accents remain visible
-- in portraits even where the renderer suppresses environment reflections.
function Ivory.polish(kind: number, color: Color3): (Color3, number)
	local tint = if kind == upper then cool elseif kind == lower or kind == horn then warm else white
	local amount = if kind == tip then 0.38 elseif kind == claw then 0.16 else 0.28
	local _, saturation, value = color:ToHSV()
	if saturation > 0.32 or value < 0.72 then
		amount *= 0.24 * value
	end
	return color:Lerp(tint, amount), shine[kind]
end

return Ivory
