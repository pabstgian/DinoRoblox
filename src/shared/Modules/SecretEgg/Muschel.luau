--!nonstrict
--[=[
	SecretEgg.Muschel – Ei des Korallviathan (18.12.2026). Perlmutt-Ei (tuerkis-weiss, rosa Funkeln) als Perle in
	einer offenen Riesenmuschel aus Pixel-Rippen (Unterschale als Schale, Oberschale hinten aufgeklappt, atmet),
	Sand-Sockel, Korallen (orange, pink, violett), wehender Seetang, Seestern, aufsteigende Luftblasen.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, holder = Common.hex, Common.add, Common.holder

local PAL = {
	main = hex("8FD9D2"), dark = hex("4FB3AE"), line = hex("E8FFFB"),
	lit1 = hex("B8EDE6"), lit2 = hex("DDFBF6"), lit3 = hex("FFFFFF"), shade = hex("2D7F86"),
	stars = { hex("FFD6F0"), hex("FFFFFF"), hex("BDF4FF") }, starCount = 40,
}
local HINGE = Vector3.new(0, -1.3, 1.05)
local TOP_OPEN = 98 -- Grad: Oberschale steht hinter dem Ei, leicht nach hinten geneigt
local SHELL_IN = { { 0, hex("FFE6F0") }, { 0.35, hex("F8BCD2") }, { 0.7, hex("F4A6C4") }, { 1, hex("E08AAE") } }

local function edge(a: number): number
	return 2.25 + 0.18 * math.abs(math.cos(9 * a))
end

--- Eine Muschelhaelfte als Faecher aus Pixel-Rippen (lokal: Scharnier im Ursprung, oeffnet nach -Z).
local function shellHalf(parent: Instance, frame: CFrame, seed: number, lift: number, size: number, bright: number)
	local rng = Random.new(seed)
	local r = 0.3
	while r < 2.45 do
		local count = math.max(4, math.floor(2.5 * r / 0.15))
		for i = 0, count do
			local a = -1.25 + 2.5 * i / count
			local rmax = edge(a)
			if r <= rmax then
				local t = r / rmax
				local rib = math.floor((a + 1.25) / 2.5 * 14 + 0.5) % 2 == 0
				local color = Common.ramp(SHELL_IN, t)
				if rib then
					color = color:Lerp(hex("C9668F"), 0.55)
				end
				if r > rmax - 0.15 then
					color = hex("C25E7E")
				end
				color = color:Lerp(Color3.new(1, 1, 1), bright)
				local y = lift * (r / 2.45) ^ 2 + (if rib then 0.03 else 0)
				add(parent, frame, "Secret_shell", Vector3.new(0.16, 0.1 + rng:NextNumber() * 0.03, 0.16) * size, CFrame.new(Vector3.new(math.sin(a) * r, y, -math.cos(a) * r) * size) * CFrame.Angles(0, -a, 0), color)
			end
		end
		r += 0.15
	end
end

local function clam(model: Model, origin: CFrame)
	local bottom = holder(model, "ShellBottom")
	shellHalf(bottom, origin * CFrame.new(HINGE), 11, 0.55, 1, 0)
	local top = holder(model, "ShellTop")
	local hinge = origin * CFrame.new(HINGE)
	shellHalf(top, hinge * CFrame.Angles(math.rad(TOP_OPEN), 0, 0), 12, -0.45, 1.3, 0.05)
	top.WorldPivot = hinge
	-- Scharnier-Wulst
	for x = -0.5, 0.5, 0.14 do
		add(bottom, origin, "Secret_hinge", Vector3.new(0.14, 0.16, 0.16), CFrame.new(HINGE + Vector3.new(x, 0.02, 0.05)), hex("B0506E"))
	end
end

--- Koralle: Stamm mit verzweigten Aesten aus Pixel-Wuerfeln, leuchtende Spitzen.
local function coral(parent: Instance, origin: CFrame, base: Vector3, color: Color3, tip: Color3, seed: number, height: number)
	local rng = Random.new(seed)
	local function branch(pos: Vector3, dir: Vector3, len: number, depth: number)
		local steps = math.max(2, math.floor(len / 0.11))
		for k = 1, steps do
			pos += dir * 0.11
			local last = k == steps
			add(parent, origin, "Secret_coral", Vector3.one * (0.16 - depth * 0.025), CFrame.new(pos), if last then tip else color, nil, if last then Enum.Material.Neon else nil)
			if depth < 2 and k == math.floor(steps * 0.55) then
				local side = Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5).Unit
				branch(pos, (dir + side * 0.9).Unit, len * 0.6, depth + 1)
				branch(pos, (dir - side * 0.9).Unit, len * 0.55, depth + 1)
			end
		end
	end
	branch(base, Vector3.yAxis, height, 0)
end

--- Seetang: Saeule aus Wuerfeln, wiegt sich (Attribut Sway = Hoehe 0..1).
local function weed(parent: Instance, origin: CFrame, base: Vector3, height: number, seed: number)
	local steps = math.floor(height / 0.12)
	for k = 0, steps - 1 do
		local f = k / steps
		local sway = math.sin(seed * 2 + f * 5) * 0.22 * f
		local part = add(parent, origin, "Secret_weed", Vector3.new(0.15, 0.13, 0.15), CFrame.new(base + Vector3.new(sway, k * 0.12, 0)), hex("1F8A55"):Lerp(hex("7FE07A"), f))
		part:SetAttribute("Sway", f)
		part:SetAttribute("Seed", seed)
		part:SetAttribute("Home", base + Vector3.new(0, k * 0.12, 0))
	end
end

local function sea(model: Model, origin: CFrame)
	Common.pillarBase(model, origin, {
		name = "Sand", seed = 909, R = 1.75, P = 0.17, floor = -1.55, height = 0.22,
		colors = { hex("B89A62"), hex("C9AC74"), hex("D9C08A"), hex("E0C894") },
		glow = { hex("FF9AC8"), hex("9AF0FF") }, glowChance = 0.04,
	})
	local reef = holder(model, "Reef")
	local floorY = -1.4
	-- zwei dichte Gruppen links und rechts (Review 18.12.2026)
	coral(reef, origin, Vector3.new(-1.45, floorY, -0.95), hex("FF6A3D"), hex("FF5A1E"), 1, 1.4)
	coral(reef, origin, Vector3.new(-1.7, floorY, -0.45), hex("9A5BFF"), hex("8A3DFF"), 3, 1.1)
	coral(reef, origin, Vector3.new(-1.2, floorY, -1.35), hex("FF5FA8"), hex("FF2E8A"), 5, 0.65)
	coral(reef, origin, Vector3.new(1.45, floorY, -0.9), hex("E84A9A"), hex("FF2E9A"), 2, 1.45)
	coral(reef, origin, Vector3.new(1.7, floorY, -0.4), hex("FF8A3D"), hex("FF9A00"), 4, 1.05)
	coral(reef, origin, Vector3.new(1.25, floorY, -1.35), hex("FF6A3D"), hex("FF5A1E"), 6, 0.6)
	local weeds = holder(model, "Weed")
	weed(weeds, origin, Vector3.new(-1.55, floorY, 1.45), 1.9, 1)
	weed(weeds, origin, Vector3.new(-1.8, floorY, 1.2), 1.4, 2)
	weed(weeds, origin, Vector3.new(1.6, floorY, 1.4), 1.7, 3)
	weed(weeds, origin, Vector3.new(1.85, floorY, 1.15), 1.2, 4)
	-- Seestern vorne links
	local star = holder(model, "Starfish")
	local c = Vector3.new(0, -1.34, -1.62)
	add(star, origin, "Secret_star", Vector3.new(0.3, 0.12, 0.3), CFrame.new(c), hex("FF7A3D"))
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2 - math.pi / 2
		for k = 1, 3 do
			add(star, origin, "Secret_star", Vector3.new(0.2, 0.1, 0.2) * (1 - k * 0.15), CFrame.new(c + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.17 * k), if k == 3 then hex("FFB07A") else hex("FF7A3D"))
		end
	end
end

local function bubbles(model: Model, origin: CFrame)
	local h = holder(model, "Bubbles")
	local rng = Random.new(321)
	for n = 1, 20 do
		local size = if n % 6 == 0 then 0.22 else 0.07 + rng:NextNumber() * 0.1
		local part = add(h, origin, "Secret_bubble", Vector3.one * size, CFrame.new(), hex("BFF6FF"), Enum.PartType.Ball, Enum.Material.Neon, 0.2)
		part:SetAttribute("X", (rng:NextNumber() - 0.5) * 3.6)
		part:SetAttribute("Z", (rng:NextNumber() - 0.5) * 2.6)
		part:SetAttribute("P", rng:NextNumber())
	end
end

local function bubbleCFrame(part: BasePart, t: number): CFrame
	local p = ((part:GetAttribute("P") or 0) + t * 0.12) % 1
	local x = (part:GetAttribute("X") or 0) + math.sin(t * 2 + p * 9) * 0.06
	return CFrame.new(x, -1.2 + p * 3.8, part:GetAttribute("Z") or 0)
end

local function build(): Model
	local model = Common.baseEgg()
	Common.recolor(model, PAL.main, PAL.dark, PAL.line)
	local origin = model:GetPivot()
	Common.shading(model, origin, PAL, 2626)
	clam(model, origin)
	sea(model, origin)
	bubbles(model, origin)
	for _, part in model.Bubbles:GetChildren() do
		part.CFrame = origin * bubbleCFrame(part, 0)
	end
	Common.light(model, origin, Vector3.new(0, 0.3, -0.8), hex("9AF6FF"), 1.8, 9)
	model.WorldPivot = origin
	return model
end

local function animate(model: Model): RBXScriptConnection
	local top = model:FindFirstChild("ShellTop")
	local weeds = model:FindFirstChild("Weed")
	local bubbleModel = model:FindFirstChild("Bubbles")
	local topHome = if top then model:GetPivot():ToObjectSpace(top:GetPivot()) else nil
	return game:GetService("RunService").Heartbeat:Connect(function()
		if model.Parent == nil or not Common.awake(model) then
			return
		end
		local origin = model:GetPivot()
		local scale = model:GetScale()
		local t = os.clock()
		if top and topHome then
			local home = topHome -- beim Start der Animation in aktueller Groesse gemessen
			top:PivotTo(origin * home * CFrame.Angles(math.rad(3) * math.sin(t * 0.9), 0, 0))
		end
		if weeds then
			for _, part in weeds:GetChildren() do
				if part:IsA("BasePart") then
					local f = part:GetAttribute("Sway") or 0
					local home: Vector3 = part:GetAttribute("Home") or Vector3.zero
					local sway = math.sin(t * 1.6 + (part:GetAttribute("Seed") or 0) * 2 + f * 5) * 0.22 * f
					part.CFrame = origin * CFrame.new((home + Vector3.new(sway, 0, sway * 0.4)) * scale)
				end
			end
		end
		if bubbleModel then
			for _, part in bubbleModel:GetChildren() do
				if part:IsA("BasePart") then
					local cf = bubbleCFrame(part, t)
					part.CFrame = origin * CFrame.new(cf.Position * scale)
				end
			end
		end
	end)
end

return { build = build, animate = animate }
