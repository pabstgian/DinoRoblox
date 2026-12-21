--!nonstrict
--[=[
	SecretEgg.Sonne – Ei des Solarphoenix (18.12.2026). Glut-Ei (dunkelrot, goldene Lichtseite, Glut-Funken) vor
	einem Sonnen-Strahlenkranz aus Pixel-Wuerfeln (weiss-gelb innen, 12 Strahlen, dreht sich langsam), oben eine
	Krone aus Flammen-Federn, unten ein Lava-Gestein-Sockel mit Flammenzungen (flackern), aufsteigende Glut.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, holder, PIXEL, onShell = Common.hex, Common.add, Common.holder, Common.PIXEL, Common.onShell

local PAL = {
	main = hex("7A1E0E"), dark = hex("5A140A"), line = hex("FF7A1A"),
	lit1 = hex("D8461E"), lit2 = hex("FF8A2E"), lit3 = hex("FFD060"), shade = hex("42100A"),
	stars = { hex("FFD36B"), hex("FF8A2A"), hex("FFF2B0") },
}
local SUN = {
	-- Gold/Weiss ohne Rot (Abstand zum Schwarzloch-Ei, Review 18.12.2026)
	{ 0.00, hex("FFFFFF") }, { 0.35, hex("FFF6C8") }, { 0.55, hex("FFE88A") }, { 0.72, hex("FFD23A") },
	{ 0.88, hex("FFB21A") }, { 1.00, hex("FF9A1A") },
}
local FLAME = { { 0, hex("FF8A1A") }, { 0.45, hex("FFB21A") }, { 0.8, hex("FFE07A") }, { 1, hex("FFF2A0") } }
local HALO_Y, HALO_Z = 0.2, 0.62
local HALO_SPEED = 0.08

local function rayRadius(a: number): number
	return 1.85 + 0.85 * (0.5 + 0.5 * math.cos(12 * a)) ^ 3
end

--- Strahlenkranz: senkrechte Pixel-Scheibe hinter dem Ei (Blick von vorne), 12 Strahlen.
local function halo(model: Model, origin: CFrame)
	local h = holder(model, "Halo")
	local pivot = origin * CFrame.new(0, HALO_Y, HALO_Z)
	local rng = Random.new(5151)
	local P = 0.15
	for gx = -2.75, 2.75, P do
		for gy = -2.75, 2.75, P do
			local r = math.sqrt(gx * gx + gy * gy)
			local a = math.atan2(gy, gx)
			local outer = rayRadius(a)
			if r <= outer and (r < outer - 0.2 or rng:NextNumber() < 0.65) then
				local t = math.clamp(r / outer + (rng:NextNumber() - 0.5) * 0.06, 0, 1)
				local depth = 0.06 + rng:NextNumber() * 0.05
				add(h, pivot, "Secret_sun", Vector3.new(P, P, depth), CFrame.new(gx, gy, rng:NextNumber() * 0.04), Common.ramp(SUN, t), nil, Enum.Material.Neon)
			end
		end
	end
	-- dunkler Ring zwischen Kern und Strahlen (Korona-Kante)
	for i = 0, 59 do
		local a = i / 60 * math.pi * 2
		local r = 1.32
		add(h, pivot, "Secret_sunRing", Vector3.new(0.14, 0.14, 0.08), CFrame.new(math.cos(a) * r, math.sin(a) * r, -0.05) * CFrame.Angles(0, 0, a), hex("FFB21A"), nil, Enum.Material.Neon)
	end
	h.WorldPivot = pivot
	return h
end

--- Flammen-Zunge aus Pixel-Wuerfeln (unten dick, oben duenn), Richtung dir.
local function tongue(parent: Instance, origin: CFrame, base: Vector3, dir: Vector3, length: number, width: number, rng: Random)
	local steps = math.max(3, math.floor(length / 0.1))
	local pos = base
	for k = 0, steps - 1 do
		local f = k / steps
		local size = width * (1 - f * 0.8) ^ 1.3
		local wobble = Vector3.new(math.sin(k * 1.3 + base.X * 5) * 0.03, 0, math.cos(k * 1.1 + base.Z * 5) * 0.03)
		local part = add(parent, origin, "Secret_flame", Vector3.new(size, 0.11, size), CFrame.new(pos + wobble), Common.ramp(FLAME, f + rng:NextNumber() * 0.08), nil, Enum.Material.Neon)
		part:SetAttribute("Flame", f)
		part:SetAttribute("Seed", rng:NextNumber())
		pos += dir * 0.1
	end
end

--- Krone aus Flammen-Federn oben auf dem Ei.
local function crest(model: Model, origin: CFrame)
	local h = holder(model, "Crest")
	local rng = Random.new(808)
	local feathers = { { t = 0, len = 1.0 }, { t = -0.55, len = 0.8 }, { t = 0.55, len = 0.8 }, { t = -1.1, len = 0.55 }, { t = 1.1, len = 0.55 } }
	for _, f in feathers do
		local side = Vector3.new(math.sin(f.t), 0, -math.cos(f.t) * 0.3)
		local base = Vector3.new(side.X * 0.22, 1.16, -0.05)
		local dir = (Vector3.new(0, 1, 0) + Vector3.new(math.sin(f.t) * 0.9, 0, 0.15)).Unit
		tongue(h, origin, base, dir, f.len, 0.24, rng)
	end
end

--- Sockel aus Lava-Gestein und Flammenzungen rundum.
local function base(model: Model, origin: CFrame)
	Common.pillarBase(model, origin, {
		name = "Rocks", seed = 2121, R = 1.7, P = 0.17, floor = -1.5, height = 0.45,
		colors = { hex("1A1210"), hex("241814"), hex("30201A"), hex("3C2A22") },
		glow = { hex("FF5A00"), hex("FF7A1A"), hex("FFB21A") }, glowChance = 0.22,
	})
	local h = holder(model, "Flames")
	local rng = Random.new(3131)
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2 + rng:NextNumber() * 0.3
		local r = 1.0 + rng:NextNumber() * 0.55
		local floorY = -1.5 + (1 - (r / 1.7) ^ 1.4) * 0.45 + 0.08
		local len = 0.3 + rng:NextNumber() ^ 2 * 0.9
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		tongue(h, origin, Vector3.new(out.X * r, floorY, out.Z * r), (Vector3.new(0, 1, 0) + out * 0.25).Unit, len, 0.16 + rng:NextNumber() * 0.08, rng)
	end
end

--- Lava-Adern: leuchtende Pixel-Pfade ueber die Schale.
local function veins(model: Model, origin: CFrame)
	local h = holder(model, "Veins")
	local rng = Random.new(4040)
	for v = 1, 7 do
		local y = -0.9 + rng:NextNumber() * 1.6
		local t = rng:NextNumber() * math.pi * 2
		for k = 1, 9 do
			local yy = math.floor(y / PIXEL + 0.5) * PIXEL
			local p, dir = onShell(yy, t, 0.03)
			local color = if k % 3 == 0 then hex("FFE07A") else hex("FF7A24")
			add(h, origin, "Secret_vein", Vector3.new(PIXEL, PIXEL, PIXEL * 0.6), CFrame.lookAt(p, p + dir), color, nil, Enum.Material.Neon)
			if rng:NextNumber() < 0.5 then
				y += PIXEL * (if rng:NextNumber() < 0.5 then 1 else -1)
			else
				t += PIXEL / math.max(0.3, Common.radiusAt(yy)) * (if v % 2 == 0 then 1 else -1)
			end
		end
	end
end

--- Aufsteigende Glut (laeuft im Kreis nach oben).
local function embers(model: Model, origin: CFrame)
	local h = holder(model, "Embers")
	local rng = Random.new(77)
	for n = 1, 26 do
		local part = add(h, origin, "Secret_ember", Vector3.one * (0.05 + rng:NextNumber() * 0.05), CFrame.new(), Common.ramp(FLAME, 0.4 + rng:NextNumber() * 0.6), nil, Enum.Material.Neon)
		part:SetAttribute("A", rng:NextNumber() * math.pi * 2)
		part:SetAttribute("R", 1.1 + rng:NextNumber() * 1.0)
		part:SetAttribute("P", rng:NextNumber())
	end
end

local function emberCFrame(part: BasePart, t: number): CFrame
	local p = ((part:GetAttribute("P") or 0) + t * 0.18) % 1
	local a = (part:GetAttribute("A") or 0) + t * 0.25
	local r = (part:GetAttribute("R") or 1.5) * (1 - p * 0.3)
	return CFrame.new(math.cos(a) * r, -1.0 + p * 3.4, math.sin(a) * r) * CFrame.Angles(t * 2, t, 0)
end

local function build(): Model
	local model = Common.baseEgg()
	Common.recolor(model, PAL.main, PAL.dark, PAL.line, true)
	local origin = model:GetPivot()
	Common.shading(model, origin, PAL, 1717)
	veins(model, origin)
	halo(model, origin)
	crest(model, origin)
	base(model, origin)
	embers(model, origin)
	for _, part in model.Embers:GetChildren() do
		part.CFrame = origin * emberCFrame(part, 0)
	end
	Common.light(model, origin, Vector3.new(0, 0.2, -0.5), hex("FF9A3A"), 2.2, 10)
	model.WorldPivot = origin
	return model
end

local function animate(model: Model): RBXScriptConnection
	local halo = model:FindFirstChild("Halo")
	local flames = {}
	for _, name in { "Flames", "Crest" } do
		local h = model:FindFirstChild(name)
		if h then
			for _, part in h:GetChildren() do
				if part:IsA("BasePart") then
					table.insert(flames, part)
				end
			end
		end
	end
	local embersModel = model:FindFirstChild("Embers")
	return game:GetService("RunService").Heartbeat:Connect(function()
		if model.Parent == nil or not Common.awake(model) then
			return
		end
		local origin = model:GetPivot()
		local scale = model:GetScale()
		local t = os.clock()
		if halo and halo:IsA("Model") then
			halo:PivotTo(origin * CFrame.new(0, HALO_Y * scale, HALO_Z * scale) * CFrame.Angles(0, 0, t * HALO_SPEED))
		end
		for _, part in flames do
			local f = part:GetAttribute("Flame") or 0
			local s = part:GetAttribute("Seed") or 0
			local flicker = 0.5 + 0.5 * math.sin(t * 9 + s * 20)
			part.Transparency = math.clamp((f - 0.45) * 1.6 * flicker, 0, 0.9)
		end
		if embersModel then
			for _, part in embersModel:GetChildren() do
				if part:IsA("BasePart") then
					local cf = emberCFrame(part, t)
					part.CFrame = origin * (cf - cf.Position + cf.Position * scale)
				end
			end
		end
	end)
end

return { build = build, animate = animate }
