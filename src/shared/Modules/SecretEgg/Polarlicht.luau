--!nonstrict
--[=[
	SecretEgg.Polarlicht – Ei des Aurorasaurus (18.12.2026). Eis-Ei (hellblau-weiss, Polarlicht-Funkeln) mit
	Eiskristallen auf der Schale und einer Kristall-Krone, hinten zwei Polarlicht-Vorhaenge aus Pixel-Saeulen
	(gruen unten, tuerkis, violett oben, wehen), Schnee-Sockel mit Eiskristall-Gruppen, fallende Schneeflocken.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, holder, PIXEL, onShell = Common.hex, Common.add, Common.holder, Common.PIXEL, Common.onShell

local PAL = {
	main = hex("7FD8FF"), dark = hex("4FB0E0"), line = hex("2A7DB8"),
	lit1 = hex("A8DDF7"), lit2 = hex("D2F2FF"), lit3 = hex("FFFFFF"), shade = hex("2F6FA8"),
	stars = { hex("7DFFB0"), hex("7DF0FF"), hex("C79BFF") }, starCount = 36,
}
local AURORA = { { 0, hex("3CFF9A") }, { 0.45, hex("3FF5FF") }, { 1, hex("B05CFF") } }
local ICE = { hex("8FE6FF"), hex("7FDCFF") }
local CURTAINS = {
	{ name = "AuroraA", radius = 1.95, from = 85, to = 275, phase = 0, height = 3.4, base = -0.75 },
	{ name = "AuroraB", radius = 2.35, from = 100, to = 260, phase = 1.7, height = 3.0, base = -0.45 },
}
local ROWS = 9

--- Eiskristall: Saeule aus Wuerfeln, die nach oben schmaler wird, leuchtende Spitze.
local function crystal(parent: Instance, origin: CFrame, base: Vector3, dir: Vector3, len: number, width: number)
	local steps = math.max(2, math.floor(len / 0.1))
	local pos = base
	for k = 0, steps - 1 do
		local f = k / steps
		local last = k == steps - 1
		local size = width * (1 - f * 0.65)
		add(parent, origin, "Secret_ice", Vector3.new(size, 0.11, size), CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.rad(90), 0, 0), if last then hex("FFFFFF") else ICE[k % #ICE + 1], nil, Enum.Material.Neon, if last then 0 else 0.2)
		pos += dir * 0.1
	end
end

local function crystals(model: Model, origin: CFrame)
	local h = holder(model, "Crystals")
	-- Krone oben
	local crown = { { t = 0, tilt = 0, len = 0.75 }, { t = 0.0, tilt = 0.55, len = 0.55 }, { t = 2.1, tilt = 0.55, len = 0.5 }, { t = 4.2, tilt = 0.55, len = 0.55 }, { t = 1.05, tilt = 0.8, len = 0.4 }, { t = 3.15, tilt = 0.8, len = 0.4 }, { t = 5.25, tilt = 0.8, len = 0.4 } }
	for _, c in crown do
		local out = Vector3.new(math.sin(c.t), 0, -math.cos(c.t))
		local dir = (Vector3.yAxis + out * c.tilt).Unit
		crystal(h, origin, Vector3.new(out.X * 0.12 * c.tilt, 1.12, out.Z * 0.12 * c.tilt), dir, c.len * 1.35, 0.26)
	end
	-- Kristalle aus der Schale (seitlich)
	-- Kristall-Gruppen auf dem Sockel
	local rng = Random.new(5555)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.5
		local r = 1.4 + rng:NextNumber() * 0.25
		local floorY = -1.5 + (1 - (r / 1.9) ^ 1.4) * 0.35
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		crystal(h, origin, Vector3.new(out.X * r, floorY, out.Z * r), (Vector3.yAxis + out * 0.35).Unit, 0.75 + rng:NextNumber() * 0.4, 0.3)
	end
end

local function columnPosition(def: any, a: number, t: number): (Vector3, number)
	local r = def.radius + 0.18 * math.sin(3 * a + t * 0.8 + def.phase)
	local base = def.base + 0.22 * math.sin(2 * a - t * 0.6 + def.phase)
	return Vector3.new(math.sin(a) * r, base, -math.cos(a) * r), base
end

--- Polarlicht-Vorhang: Saeulen aus leuchtenden Pixeln entlang eines Bogens hinter dem Ei.
local function curtain(model: Model, origin: CFrame, def: any)
	local h = holder(model, def.name)
	local from, to = math.rad(def.from), math.rad(def.to)
	local count = math.floor((to - from) * def.radius / 0.14)
	for i = 0, count do
		local a = from + (to - from) * i / count
		local edge = math.min(i, count - i) / count
		local back = math.max(0, -math.cos(a)) -- hinter dem Ei hoeher, damit der Vorhang ueber dem Ei sichtbar ist
		local colHeight = def.height * (0.75 + 0.25 * math.abs(math.sin(a * 5 + def.phase)) + 0.35 * back) * math.clamp(edge * 6, 0.25, 1)
		for k = 0, ROWS - 1 do
			local f = k / (ROWS - 1)
			local part = add(h, origin, "Secret_aurora", Vector3.new(0.15, colHeight / ROWS + 0.02, 0.05), CFrame.new(), Common.ramp(AURORA, f), nil, Enum.Material.Neon, 0.15 + 0.7 * f)
			part:SetAttribute("A", a)
			part:SetAttribute("Row", k)
			part:SetAttribute("H", colHeight)
		end
	end
	return h
end

local function placeCurtain(origin: CFrame, h: Model, def: any, t: number, scale: number)
	for _, part in h:GetChildren() do
		if part:IsA("BasePart") then
			local a = part:GetAttribute("A") or 0
			local k = part:GetAttribute("Row") or 0
			local colHeight = part:GetAttribute("H") or 1
			local pos = columnPosition(def, a, t)
			local y = pos.Y + (k + 0.5) * colHeight / ROWS
			local sway = 0.06 * k * math.sin(t * 1.3 + a * 4)
			local p = Vector3.new(pos.X + math.cos(a) * sway, y, pos.Z + math.sin(a) * sway)
			part.CFrame = origin * CFrame.new(p * scale) * CFrame.Angles(0, -a, 0)
		end
	end
end

local function snow(model: Model, origin: CFrame)
	Common.pillarBase(model, origin, {
		name = "Snow", seed = 4848, R = 1.9, P = 0.17, floor = -1.5, height = 0.35,
		colors = { hex("A9C4D4"), hex("BCD4E2"), hex("CFE3EE"), hex("DCEBF3") },
		glow = { hex("7DF0FF"), hex("7DFFB0") }, glowChance = 0.05,
	})
	local h = holder(model, "Flakes")
	local rng = Random.new(66)
	for n = 1, 24 do
		local part = add(h, origin, "Secret_flake", Vector3.one * (0.05 + rng:NextNumber() * 0.04), CFrame.new(), hex("FFFFFF"), nil, Enum.Material.Neon, 0.1)
		part:SetAttribute("X", (rng:NextNumber() - 0.5) * 4)
		part:SetAttribute("Z", (rng:NextNumber() - 0.5) * 3)
		part:SetAttribute("P", rng:NextNumber())
	end
end

local function flakeCFrame(part: BasePart, t: number): CFrame
	local p = ((part:GetAttribute("P") or 0) + t * 0.08) % 1
	local x = (part:GetAttribute("X") or 0) + math.sin(t * 1.2 + p * 12) * 0.12
	return CFrame.new(x, 2.4 - p * 3.8, part:GetAttribute("Z") or 0) * CFrame.Angles(t, t * 0.7, 0)
end

local function build(): Model
	local model = Common.baseEgg()
	Common.recolor(model, PAL.main, PAL.dark, PAL.line)
	local origin = model:GetPivot()
	Common.shading(model, origin, PAL, 4747)
	crystals(model, origin)
	for _, def in CURTAINS do
		local h = curtain(model, origin, def)
		placeCurtain(origin, h, def, 0, 1)
	end
	snow(model, origin)
	for _, part in model.Flakes:GetChildren() do
		part.CFrame = origin * flakeCFrame(part, 0)
	end
	Common.light(model, origin, Vector3.new(0, 0.6, 1.2), hex("7DFFD0"), 2, 10)
	model.WorldPivot = origin
	return model
end

local function animate(model: Model): RBXScriptConnection
	local curtains = {}
	for _, def in CURTAINS do
		local h = model:FindFirstChild(def.name)
		if h then
			table.insert(curtains, { model = h, def = def })
		end
	end
	local flakes = model:FindFirstChild("Flakes")
	return game:GetService("RunService").Heartbeat:Connect(function()
		if model.Parent == nil or not Common.awake(model) then
			return
		end
		local origin = model:GetPivot()
		local scale = model:GetScale()
		local t = os.clock()
		for _, c in curtains do
			placeCurtain(origin, c.model, c.def, t, scale)
		end
		if flakes then
			for _, part in flakes:GetChildren() do
				if part:IsA("BasePart") then
					local cf = flakeCFrame(part, t)
					part.CFrame = origin * (cf - cf.Position + cf.Position * scale)
				end
			end
		end
	end)
end

return { build = build, animate = animate }
