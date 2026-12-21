--!nonstrict
--[=[
	SecretEgg.Sanduhr – Ei des Chronodon (18.12.2026). Nachtblaues Ei mit goldenen Wellen und Sternen in einem
	Sanduhr-Gestell: goldene Deck- und Bodenplatte (Bodenplatte mit leuchtendem Zifferblatt), vier gedrehte Saeulen,
	zwei Sandstroeme fallen von oben auf einen Sandhaufen, hinten ein grosses und seitlich zwei kleine Zahnraeder
	(drehen sich), blaue Zeit-Funken kreisen.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, holder = Common.hex, Common.add, Common.holder

local PAL = {
	main = hex("1E2E5C"), dark = hex("121C3E"), line = hex("D9A93A"),
	lit1 = hex("2E4482"), lit2 = hex("4A64B0"), lit3 = hex("7F9AE0"), shade = hex("0A1028"),
	stars = { hex("FFD36A"), hex("FFF0B0"), hex("9AD8FF") }, starCount = 36,
}
local GOLD = { hex("9A7228"), hex("C9962E"), hex("E8B83A"), hex("FFD86B") }
local SAND = { hex("C9A25A"), hex("DDB86C"), hex("EED08A") }
local TOP_Y, BOTTOM_Y, PLATE_R = 1.5, -1.42, 1.72
local GEARS = {
	{ name = "GearBig", pos = Vector3.new(0, 0.55, 1.75), radius = 1.75, teeth = 20, speed = 0.2 },
	{ name = "GearL", pos = Vector3.new(-1.62, 0.7, 0.35), radius = 0.62, teeth = 10, speed = -0.6, yaw = 70 },
	{ name = "GearR", pos = Vector3.new(1.62, 0.7, 0.35), radius = 0.62, teeth = 10, speed = 0.6, yaw = -70 },
}

--- Runde Platte aus Pixel-Wuerfeln mit Randwulst.
local function plate(parent: Instance, origin: CFrame, y: number, seed: number)
	local rng = Random.new(seed)
	local P = 0.15
	for gx = -PLATE_R, PLATE_R, P do
		for gz = -PLATE_R, PLATE_R, P do
			local r = math.sqrt(gx * gx + gz * gz)
			if r <= PLATE_R then
				local rim = r > PLATE_R - 0.18
				local color = if rim then GOLD[4] else GOLD[rng:NextInteger(2, 3)]
				local h = if rim then 0.2 else 0.14
				add(parent, origin, "Secret_plate", Vector3.new(P, h, P), CFrame.new(gx, y + (if rim then 0.03 else 0), gz), color, nil, if rim and rng:NextNumber() < 0.5 then Enum.Material.Neon else nil)
			end
		end
	end
end

--- Gedrehte Saeule: Wuerfel versetzt im Kreis (Spirale), oben und unten Knauf.
local function pillar(parent: Instance, origin: CFrame, x: number, z: number)
	local y = BOTTOM_Y + 0.1
	local k = 0
	while y < TOP_Y - 0.08 do
		local a = k * 0.9
		local w = 1 - 0.24 * math.sin(math.pi * (y - BOTTOM_Y) / (TOP_Y - BOTTOM_Y))
		add(parent, origin, "Secret_pillar", Vector3.new(0.15, 0.12, 0.15), CFrame.new(x * w + math.cos(a) * 0.05, y, z * w + math.sin(a) * 0.05), if k % 2 == 0 then GOLD[3] else GOLD[2])
		y += 0.12
		k += 1
	end
	for _, yy in { BOTTOM_Y + 0.12, TOP_Y - 0.12 } do
		add(parent, origin, "Secret_knob", Vector3.new(0.26, 0.14, 0.26), CFrame.new(x, yy, z), GOLD[4], nil, Enum.Material.Neon)
	end
end

--- Zifferblatt auf der Bodenplatte: 12 leuchtende Striche.
local function dial(parent: Instance, origin: CFrame)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local long = i % 3 == 0
		local r = 1.12
		add(parent, origin, "Secret_tick", Vector3.new(0.1, 0.05, if long then 0.26 else 0.16), CFrame.new(math.cos(a) * r, BOTTOM_Y + 0.08, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), if long then hex("9AF0FF") else hex("5FC8FF"), nil, Enum.Material.Neon)
	end
end

--- Zahnrad (senkrecht, Blick von vorne) aus Pixel-Wuerfeln.
local function gear(model: Model, origin: CFrame, def: any): Model
	local h = holder(model, def.name)
	local pivot = origin * CFrame.new(def.pos) * CFrame.Angles(0, math.rad(def.yaw or 0), 0)
	local R = def.radius
	local P = if R > 1 then 0.13 else 0.1
	local ringCount = math.floor(2 * math.pi * R / P)
	for i = 0, ringCount - 1 do
		local a = i / ringCount * math.pi * 2
		for _, rr in { R, R - P } do
			add(h, pivot, "Secret_gear", Vector3.new(P, P, 0.1), CFrame.new(math.cos(a) * rr, math.sin(a) * rr, 0) * CFrame.Angles(0, 0, a), GOLD[3])
		end
	end
	for i = 0, def.teeth - 1 do
		local a = i / def.teeth * math.pi * 2
		add(h, pivot, "Secret_tooth", Vector3.new(P * 1.6, P * 1.4, 0.1), CFrame.new(math.cos(a) * (R + P), math.sin(a) * (R + P), 0) * CFrame.Angles(0, 0, a), GOLD[4])
	end
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		local r = P
		while r < R - P do
			add(h, pivot, "Secret_spoke", Vector3.new(P, P, 0.08), CFrame.new(math.cos(a) * r, math.sin(a) * r, 0), GOLD[2])
			r += P
		end
	end
	add(h, pivot, "Secret_hub", Vector3.new(P * 2.4, P * 2.4, 0.14), CFrame.new(), GOLD[1])
	h.WorldPivot = pivot
	return h
end

--- Sandhaufen um das Ei und zwei Sandstroeme von der Deckplatte.
local function sand(model: Model, origin: CFrame)
	local h = holder(model, "Sand")
	local rng = Random.new(616)
	local P = 0.14
	for gx = -1.2, 1.2, P do
		for gz = -1.2, 1.2, P do
			local r = math.sqrt(gx * gx + gz * gz)
			if r < 1.15 and r > 0.35 then
				local hh = 0.05 + (1 - r / 1.15) * 0.22 + rng:NextNumber() * 0.05
				add(h, origin, "Secret_sand", Vector3.new(P, hh, P), CFrame.new(gx, BOTTOM_Y + 0.07 + hh / 2, gz), SAND[rng:NextInteger(1, #SAND)])
			end
		end
	end
	for gx = -0.9, 0.9, P do
		for gz = -0.9, 0.9, P do
			local r = math.sqrt(gx * gx + gz * gz)
			if r < 0.85 then
				local hh = 0.04 + (1 - r / 0.85) ^ 1.5 * 0.45 + rng:NextNumber() * 0.04
				add(h, origin, "Secret_sand", Vector3.new(P, hh, P), CFrame.new(gx, TOP_Y + 0.07 + hh / 2, gz), SAND[rng:NextInteger(1, #SAND)])
			end
		end
	end
	local stream = holder(model, "Stream")
	for _, x in { -1.02, 1.02 } do
		add(stream, origin, "Secret_spout", Vector3.new(0.22, 0.12, 0.22), CFrame.new(x, TOP_Y - 0.12, -0.95), GOLD[1])
		for k = 0, 21 do
			local part = add(stream, origin, "Secret_grain", Vector3.new(0.08, 0.08, 0.08), CFrame.new(), hex("FFD27A"), nil, Enum.Material.Neon)
			part:SetAttribute("X", x)
			part:SetAttribute("P", k / 22)
		end
	end
end

local function grainCFrame(part: BasePart, t: number): CFrame
	local p = ((part:GetAttribute("P") or 0) + t * 0.6) % 1
	local x = (part:GetAttribute("X") or 0) + math.sin(p * 40) * 0.015
	return CFrame.new(x, TOP_Y - 0.2 - p * (TOP_Y - BOTTOM_Y - 0.35), -0.95)
end

local function sparks(model: Model, origin: CFrame)
	local h = holder(model, "Sparks")
	local rng = Random.new(1212)
	for n = 1, 16 do
		local part = add(h, origin, "Secret_spark", Vector3.one * 0.07, CFrame.new(), if n % 3 == 0 then hex("FFE07A") else hex("8AE6FF"), nil, Enum.Material.Neon)
		part:SetAttribute("A", rng:NextNumber() * math.pi * 2)
		part:SetAttribute("Y", -0.8 + rng:NextNumber() * 2.0)
		part:SetAttribute("R", 1.65 + rng:NextNumber() * 0.4)
	end
end

local function sparkCFrame(part: BasePart, t: number): CFrame
	local a = (part:GetAttribute("A") or 0) + t * 0.35
	local r = part:GetAttribute("R") or 1.8
	return CFrame.new(math.cos(a) * r, (part:GetAttribute("Y") or 0) + math.sin(t + a) * 0.08, math.sin(a) * r)
end

local function build(): Model
	local model = Common.baseEgg()
	Common.recolor(model, PAL.main, PAL.dark, PAL.line)
	local origin = model:GetPivot()
	Common.shading(model, origin, PAL, 3535)
	local frame = holder(model, "Frame")
	plate(frame, origin, BOTTOM_Y, 1)
	plate(frame, origin, TOP_Y, 2)
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		pillar(frame, origin, math.cos(a) * 1.5, math.sin(a) * 1.5)
	end
	dial(frame, origin)
	local glow = holder(model, "GlowRing")
	for i = 0, 47 do
		local a = i / 48 * math.pi * 2
		add(glow, origin, "Secret_glow", Vector3.new(0.16, 0.16, 0.06), CFrame.new(math.cos(a) * 1.08, 0.05 + math.sin(a) * 1.3, 0.85) * CFrame.Angles(0, 0, a), hex("FFD86B"), nil, Enum.Material.Neon, 0.45)
	end
	for _, def in GEARS do
		gear(model, origin, def)
	end
	sand(model, origin)
	sparks(model, origin)
	for _, part in model.Stream:GetChildren() do
		if part.Name == "Secret_grain" then
			part.CFrame = origin * grainCFrame(part, 0)
		end
	end
	for _, part in model.Sparks:GetChildren() do
		part.CFrame = origin * sparkCFrame(part, 0)
	end
	Common.light(model, origin, Vector3.new(0, 0.3, -1.0), hex("BFD8FF"), 1.6, 9)
	model.WorldPivot = origin
	return model
end

local function animate(model: Model): RBXScriptConnection
	local gearModels = {}
	for _, def in GEARS do
		local g = model:FindFirstChild(def.name)
		if g then
			table.insert(gearModels, { model = g, def = def })
		end
	end
	local stream = model:FindFirstChild("Stream")
	local sparkModel = model:FindFirstChild("Sparks")
	return game:GetService("RunService").Heartbeat:Connect(function()
		if model.Parent == nil or not Common.awake(model) then
			return
		end
		local origin = model:GetPivot()
		local scale = model:GetScale()
		local t = os.clock()
		for _, g in gearModels do
			local def = g.def
			g.model:PivotTo(origin * CFrame.new(def.pos * scale) * CFrame.Angles(0, math.rad(def.yaw or 0), 0) * CFrame.Angles(0, 0, t * def.speed))
		end
		if stream then
			for _, part in stream:GetChildren() do
				if part.Name == "Secret_grain" and part:IsA("BasePart") then
					part.CFrame = origin * CFrame.new(grainCFrame(part, t).Position * scale)
				end
			end
		end
		if sparkModel then
			for _, part in sparkModel:GetChildren() do
				if part:IsA("BasePart") then
					part.CFrame = origin * CFrame.new(sparkCFrame(part, t).Position * scale)
				end
			end
		end
	end)
end

return { build = build, animate = animate }
