--!strict
-- Paint the existing skin, stripes and scutes once in the rig's rest pose.
-- Variants bypass this pass. Keep eyes, mouths, horns and bespoke trim intact.
local DinoPigment = {}
local hex = Color3.fromHex

type Finish = {
	low: Color3, body: Color3, high: Color3, band: Color3,
	ridge: Color3, spot: Color3, belly: Color3,
}

local finishes: {[string]: Finish} = {
	Carnotaurus = { -- Ember
		low = hex("9F0831"), body = hex("F31818"), high = hex("FF5723"), band = hex("74102D"),
		ridge = hex("FF992D"), spot = hex("FFB75A"), belly = hex("FFDD92"),
	},
	Mussaurus = { -- Honey
		low = hex("E95E20"), body = hex("FF9A22"), high = hex("FFCB35"), band = hex("CC5318"),
		ridge = hex("FFDC59"), spot = hex("FFF1AA"), belly = hex("FFEDAD"),
	},
	Brachiosaurus = { -- Reef
		low = hex("005C89"), body = hex("0AB9BE"), high = hex("48EFC3"), band = hex("115285"),
		ridge = hex("89FFCE"), spot = hex("FFDC6A"), belly = hex("FFEDAB"),
	},
	Triceratops = { -- Sunburst
		low = hex("9A452D"), body = hex("ED8429"), high = hex("FFB037"), band = hex("7D2926"),
		ridge = hex("FFDD55"), spot = hex("35F7DE"), belly = hex("FFE7AE"),
	},
}

local frillBase, frillEdge = hex("DD531F"), hex("FFB01D")
local rimBase, rimEdge = hex("0B2148"), hex("14666D")
local coral, cheekGold = hex("FF785B"), hex("FF9C36")
local ink, shade = hex("201433"), hex("292255")
local cream, ice, lime = hex("FFE593"), hex("AFF9FF"), hex("DBFF8B")

local function skinColor(base: Color3, h: number, finish: Finish?): Color3
	if finish then
		return if h < .55 then finish.low:Lerp(finish.body, h / .55)
			else finish.body:Lerp(finish.high, (h - .55) / .45)
	end
	-- Preserve each species' own hue, including near-black and pale palettes.
	local hue, saturation, value = base:ToHSV()
	local light = if base.B > base.R and base.B > base.G then ice elseif base.G > base.R then lime else cream
	local body = Color3.fromHSV(hue, math.min(1, saturation * 1.09), math.min(1, value * 1.07))
	if h < .5 then
		return body:Lerp(shade, (.5 - h) * .58)
	end
	return body:Lerp(light, (h - .5) * .34 * value)
end

function DinoPigment.color(id: string, name: string, role: string, base: Color3, height: number): Color3
	local finish = finishes[id]
	local h = math.clamp(height, 0, 1)
	if finish then
		if id == "Triceratops" then
			if name:match("^frill%d") then return frillBase:Lerp(frillEdge, h * h) end
			if name:match("^frillrim") then return rimBase:Lerp(rimEdge, h * h) end
			if name == "frillmid" then return rimBase end
			if name:match("^frillin") then return frillEdge:Lerp(finish.ridge, h) end
			if name:match("^frillspot") or name:match("^cheek") then return finish.spot end
		elseif id == "Mussaurus" then
			if name:match("^cpad") then return coral end
			if name == "snout2" or name == "jaw" then return finish.belly end
		elseif id == "Carnotaurus" then
			if name:match("^cheek") then return cheekGold end
			if name == "jaw" then return finish.high:Lerp(cheekGold, .45) end
		end
	end
	if role == "g" then
		if name:match("^[A-Z]") or name:match("^horn") or name:match("^eye") or name:match("^ebump") then return base end
		return skinColor(base, h, finish)
	end
	if role == "b" and (name == "throat" or name == "jawbot" or name:match("^s%d+bel")) then
		return if finish then finish.belly else base:Lerp(cream, .16)
	end
	if role ~= "gl" and role ~= "gd" and role ~= "gdd" then return base end
	local spot = name:match("^spot%d") or name:match("^Scute[LR]%d$")
	if finish and spot then return finish.spot end
	local segment = name:match("^s%d+")
	if segment and name:find("eye", 1, true) then return base end
	if spot or segment or name == "crantop" or name == "snouttop" or name:match("^cheek") or name:match("^streak") then
		if role == "gl" then
			return if finish then finish.ridge else base:Lerp(if base.B > base.R then ice else cream, .32)
		end
		local stripe = if finish then finish.band else base
		return stripe:Lerp(ink, if role == "gdd" then .4 else .26 - .15 * h)
	end
	return base
end

return DinoPigment
