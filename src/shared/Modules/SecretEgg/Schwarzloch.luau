--!nonstrict
--[=[
	SecretEgg.Schwarzloch – Ei der Sternschwinge (18.12.2026, Design vom Nutzer gewaehlt).
	Dunkelviolettes Pixel-Ei, schraege Feuer-Scheibe aus Pixel-Wuerfeln (dreht sich), Geroell-Sockel, Funken.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, baseEgg, PIXEL, radiusAt, onShell = Common.hex, Common.add, Common.baseEgg, Common.PIXEL, Common.radiusAt, Common.onShell

-- ===================== Stil "Schwarzloch" (18.12.2026) =====================
-- Dunkelviolettes Pixel-Ei mit Licht/Schatten-Pixeln und Sternen, darum eine schraege Feuer-Scheibe aus kleinen
-- Pixel-Wuerfeln (innen weiss, dann gelb, orange, rot, aussen ausgefranst), darunter ein Sockel aus Geroell-Saeulen
-- mit violetten Leuchtsteinen, dazu schwebende Brocken und Funken. Feste Zufallszahlen: jedes Ei sieht gleich aus.
local HOLE = {
	shell = hex("241D33"), shellDark = hex("150F1F"), shellLine = hex("3C3157"),
	lit1 = hex("4A3B70"), lit2 = hex("6B55A3"), lit3 = hex("9479D6"), shade = hex("0C0913"),
	star = { hex("FFFFFF"), hex("D9C6FF"), hex("FFFFFF"), hex("B693FF") }, -- 18.12.2026: Rosa raus (Review: wirkte wie Fehlfarbe)
	-- 18.12.2026: weicherer Verlauf (Wunsch des Nutzers): weiss, creme, gold, orange, rot, aussen dunkles Karmin-Violett
	disk = {
		{ 0.00, hex("FFFFFF") }, { 0.07, hex("FFF9DC") }, { 0.18, hex("FFEB7A") }, { 0.32, hex("FFCB3D") },
		{ 0.46, hex("FFA530") }, { 0.60, hex("FF7A2C") }, { 0.74, hex("F2502C") }, { 0.86, hex("C8302F") },
		{ 1.00, hex("6E1A3A") },
	},
	ember = hex("3A1E14"),
	rock = { hex("26232F"), hex("312D3D"), hex("3E3A4C"), hex("4E495E") },
	glow = { hex("8C6BFF"), hex("B48CFF") },
}
local DISK_TILT = CFrame.Angles(math.rad(-20), 0, math.rad(-13)) -- schraeg (Wunsch des Nutzers)
local DISK_Y = -0.05 -- 18.12.2026: hoeher (Wunsch des Nutzers)
local DISK_SPEED = 0.12

local function rampColor(t: number): Color3
	local stops = HOLE.disk
	for i = 2, #stops do
		if t <= stops[i][1] then
			local a, b = stops[i - 1], stops[i]
			return a[2]:Lerp(b[2], (t - a[1]) / (b[1] - a[1]))
		end
	end
	return stops[#stops][2]
end

local function holeShell(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local group = part.Name:match("^Egg_(.+)$")
			if group == "egg" or group == nil or group == "core" then
				part.Color = HOLE.shell
			elseif group:match("%d+$") then
				part.Color = HOLE.shellDark
			else
				part.Color = HOLE.shellLine
			end
			part.Material = Enum.Material.SmoothPlastic
		end
	end
end

--- Licht von oben links vorne: helle Pixel auf der Lichtseite, dunkle auf der Schattenseite, dazu Sterne.
local function holeShading(model: Model, origin: CFrame)
	local holder = Instance.new("Model")
	holder.Name = "Shading"
	holder.Parent = model
	local light = Vector3.new(-0.55, 0.65, -0.55).Unit
	local rng = Random.new(4242)
	local y = -1.1
	while y < 1.15 do
		local r = radiusAt(y)
		if r > 0.12 then
			local cells = math.max(6, math.floor(2 * math.pi * r / PIXEL))
			for i = 0, cells - 1 do
				local t = (i + rng:NextNumber() * 0.3) / cells * math.pi * 2
				local p, dir = onShell(y, t, 0.012)
				local slope = (radiusAt(y + 0.05) - radiusAt(y - 0.05)) / 0.1
				local normal = (dir - Vector3.new(0, slope, 0)).Unit
				local d = normal:Dot(light) + (rng:NextNumber() - 0.5) * 0.25
				local color
				if d > 0.9 then
					color = HOLE.lit3
				elseif d > 0.74 then
					color = HOLE.lit2
				elseif d > 0.52 then
					color = if rng:NextNumber() < 0.6 then HOLE.lit1 else nil
				elseif d < -0.45 then
					color = if rng:NextNumber() < 0.7 then HOLE.shade else nil
				end
				if color then
					add(holder, origin, "Secret_px", Vector3.new(PIXEL, PIXEL, PIXEL * 0.6), CFrame.lookAt(p, p + dir), color)
				end
			end
		end
		y += PIXEL
	end
	for n = 1, 34 do
		local yy = -0.9 + rng:NextNumber() * 1.95
		local t = rng:NextNumber() * math.pi * 2
		local p, dir = onShell(math.floor(yy / PIXEL + 0.5) * PIXEL, t, 0.03)
		local size = if n % 7 == 0 then PIXEL * 1.2 else PIXEL * 0.7
		add(holder, origin, "Secret_star", Vector3.new(size, size, PIXEL * 0.5), CFrame.lookAt(p, p + dir), HOLE.star[n % #HOLE.star + 1], nil, Enum.Material.Neon)
	end
end

--- Feuer-Scheibe aus Pixel-Wuerfeln auf einem Raster (innen 0.98, aussen ausgefranst bis 2.1).
local function holeDisk(model: Model, origin: CFrame)
	local holder = Instance.new("Model")
	holder.Name = "Disk"
	holder.Parent = model
	local pivot = origin * CFrame.new(0, DISK_Y, 0)
	local rng = Random.new(777)
	local P = 0.12
	local R0, R1 = 0.98, 2.1
	for gx = -R1, R1, P do
		for gz = -R1, R1, P do
			local r = math.sqrt(gx * gx + gz * gz)
			local t = (r - R0) / (R1 - R0)
			local keep = r >= R0 and r <= R1 and (t < 0.72 or rng:NextNumber() > (t - 0.72) * 3.1)
			if keep then
				local side = math.cos(math.atan2(gz, gx) - 2.4) -- eine Seite heller
				local tt = math.clamp(t - side * 0.07 + (rng:NextNumber() - 0.5) * 0.05, 0, 1)
				local dark = t > 0.55 and rng:NextNumber() < 0.02 + (t - 0.55) * 0.06
				local color = if dark then HOLE.ember else rampColor(tt)
				local h = 0.06 + rng:NextNumber() * 0.05 + (if rng:NextNumber() < 0.08 then 0.06 else 0)
				local dy = (rng:NextNumber() - 0.5) * 0.04
				add(holder, pivot, "Secret_disk", Vector3.new(P, h, P), CFrame.new(gx, dy, gz), color, nil, if dark then nil else Enum.Material.Neon)
			end
		end
	end
	-- Funken knapp ueber der Scheibe
	for n = 1, 22 do
		local a = rng:NextNumber() * math.pi * 2
		local r = R0 + rng:NextNumber() * (R1 - R0)
		local size = 0.05 + rng:NextNumber() * 0.05
		add(holder, pivot, "Secret_ember", Vector3.one * size, CFrame.new(math.cos(a) * r, 0.1 + rng:NextNumber() * 0.25, math.sin(a) * r), rampColor(rng:NextNumber() * 0.6), nil, Enum.Material.Neon)
	end
	holder.WorldPivot = pivot
	holder:PivotTo(pivot * DISK_TILT)
end

--- Sockel: Geroell-Saeulen auf einem Raster, in der Mitte hoeher, Rand ausgefranst.
local function holeRubble(model: Model, origin: CFrame)
	local holder = Instance.new("Model")
	holder.Name = "Rubble"
	holder.Parent = model
	local rng = Random.new(1313)
	local P = 0.17
	local R = 1.95
	local floor = -1.5
	for gx = -R, R, P do
		for gz = -R, R, P do
			local r = math.sqrt(gx * gx + gz * gz)
			if r <= R and (r < R * 0.75 or rng:NextNumber() > (r / R - 0.75) * 3.2) then
				local h = (1 - (r / R) ^ 1.4) * 0.5 + rng:NextNumber() * 0.1 + 0.04
				local glow = rng:NextNumber() < 0.13
				local color = if glow then HOLE.glow[rng:NextInteger(1, #HOLE.glow)] else HOLE.rock[math.clamp(math.floor(h / 0.1) + rng:NextInteger(0, 1), 1, #HOLE.rock)]
				add(holder, origin, "Secret_rubble", Vector3.new(P, h, P), CFrame.new(gx, floor + h / 2, gz), color, nil, if glow then Enum.Material.Neon else nil)
			end
		end
	end
	-- lose Brocken am Rand und schwebende Steine
	for n = 1, 18 do
		local a = rng:NextNumber() * math.pi * 2
		local r = R + 0.05 + rng:NextNumber() * 0.35
		local size = 0.1 + rng:NextNumber() * 0.12
		local float = n % 3 == 0
		local yy = if float then -0.9 + rng:NextNumber() * 0.5 else floor + size / 2
		local part = add(holder, origin, "Secret_rock", Vector3.one * size, CFrame.new(math.cos(a) * r, yy, math.sin(a) * r) * CFrame.Angles(rng:NextNumber() * 3, rng:NextNumber() * 3, 0), if n % 5 == 0 then HOLE.glow[1] else HOLE.rock[rng:NextInteger(1, 3)], nil, if n % 5 == 0 then Enum.Material.Neon else nil)
		if float then
			part:SetAttribute("Float", rng:NextNumber())
		end
	end
end

--- Sterne-Funken im Raum um das Ei (blinken).
local function holeStars(model: Model, origin: CFrame)
	local holder = Instance.new("Model")
	holder.Name = "Stars"
	holder.Parent = model
	local rng = Random.new(99)
	for n = 1, 26 do
		local a = rng:NextNumber() * math.pi * 2
		local r = 1.3 + rng:NextNumber() * 1.1
		local yy = 0.1 + rng:NextNumber() * 2.0
		local size = if n % 6 == 0 then 0.09 else 0.055
		local part = add(holder, origin, "Secret_spark", Vector3.one * size, CFrame.new(math.cos(a) * r, yy, math.sin(a) * r), HOLE.star[n % #HOLE.star + 1], nil, Enum.Material.Neon)
		part:SetAttribute("Phase", rng:NextNumber())
	end
end

local function holeLight(model: Model, origin: CFrame)
	local anchor = model:FindFirstChild("Egg_core", true) or model:FindFirstChildWhichIsA("BasePart", true)
	if anchor == nil then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SecretGlow"
	attachment.Parent = anchor -- erst parenten, dann WorldCFrame setzen
	attachment.WorldCFrame = origin * CFrame.new(0, DISK_Y, 0)
	local light = Instance.new("PointLight")
	light.Color = hex("FF9A2A")
	light.Brightness = 2
	light.Range = 9
	light.Shadows = false
	light.Parent = attachment
end

local function buildBlackHole(): Model
	local model = baseEgg()
	holeShell(model)
	local origin = model:GetPivot()
	holeShading(model, origin)
	holeDisk(model, origin)
	holeRubble(model, origin)
	holeStars(model, origin)
	holeLight(model, origin)
	model.WorldPivot = origin
	return model
end

local function animateBlackHole(model: Model): RBXScriptConnection
	local disk = model:FindFirstChild("Disk")
	local stars = model:FindFirstChild("Stars")
	local rubble = model:FindFirstChild("Rubble")
	local floaters = {}
	if rubble then
		for _, part in rubble:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("Float") then
				table.insert(floaters, { part = part, base = model:GetPivot():ToObjectSpace(part.CFrame), phase = part:GetAttribute("Float") })
			end
		end
	end
	return game:GetService("RunService").Heartbeat:Connect(function()
		if model.Parent == nil or not Common.awake(model) then
			return
		end
		local origin = model:GetPivot()
		local scale = model:GetScale()
		local t = os.clock()
		if disk and disk:IsA("Model") then
			disk:PivotTo(origin * CFrame.new(0, DISK_Y * scale, 0) * DISK_TILT * CFrame.Angles(0, t * DISK_SPEED, 0))
		end
		if stars then
			for _, part in stars:GetChildren() do
				if part:IsA("BasePart") then
					part.Transparency = 0.5 + 0.5 * math.sin(t * 2.2 + (part:GetAttribute("Phase") or 0) * 6.28)
				end
			end
		end
		for _, f in floaters do
			f.part.CFrame = origin * f.base * CFrame.new(0, math.sin(t * 1.4 + f.phase * 6.28) * 0.06 * scale, 0)
		end
	end)
end

return {
	build = buildBlackHole,
	animate = animateBlackHole,
}
