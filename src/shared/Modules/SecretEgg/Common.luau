--!nonstrict
--[=[
	SecretEgg.Common – gemeinsame Bausteine der 5 Secret-Eier (18.12.2026): Mesh-Ei (MeteorEgg), Schalen-Profil,
	Teile anlegen, Licht/Schatten-Pixel, Pixel-Raster. Alle Masse in Ei-Einheiten (Ei ~1.9 breit, ~2.4 hoch,
	Pivot = Mitte, vorne = -Z). Zusatzteile heissen "Secret_*" (EggShow entfernt Deco/Platform/Rim/Nest/Fx).
]=]

local Modules = script.Parent.Parent
local EggModel = require(Modules:WaitForChild("EggModel"))
local MeteorEgg = require(Modules:WaitForChild("MeteorEgg"))

local Common = {}

function Common.hex(s: string): Color3
	return Color3.fromHex(s)
end

function Common.add(parent: Instance, origin: CFrame, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, material: Enum.Material?, transparency: number?)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = origin * cf
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Parent = parent
	return part
end

function Common.holder(model: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = model
	return m
end

function Common.baseEgg(): Model
	local ok, model = pcall(MeteorEgg.build, "Trias_1", "None")
	if ok and model then
		return model
	end
	warn("[SecretEgg] Mesh-Ei fehlt, Block-Ei als Ersatz: " .. tostring(model))
	local block = EggModel.build("Trias_1")
	local cf = block:GetBoundingBox()
	block.WorldPivot = cf
	return block
end

--- Schalen-Profil des Mesh-Eis (gleich wie PassEgg, gemessen 16.12.2026).
Common.PIXEL = 2 / 17
local PROFILE = {
	0.412, 0.530, 0.588, 0.647, 0.706, 0.765, 0.776, 0.823, 0.853, 0.882, 0.882, 0.890, 0.941, 0.941, 0.941,
	0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.941, 0.890, 0.882, 0.882, 0.882, 0.853,
	0.823, 0.765, 0.765, 0.735, 0.706, 0.647, 0.588, 0.529, 0.471, 0.412, 0.353, 0.235, 0,
}

function Common.radiusAt(y: number): number
	return PROFILE[math.clamp(math.floor(y * 17) + 22, 1, #PROFILE)]
end

--- Punkt auf der Schale bei Hoehe y und Winkel t (0 = vorne, -Z), out = Abstand nach aussen.
function Common.onShell(y: number, t: number, out: number): (Vector3, Vector3)
	local r = Common.radiusAt(y) + out
	local dir = Vector3.new(math.sin(t), 0, -math.cos(t))
	return Vector3.new(dir.X * r, y, dir.Z * r), dir
end

--- Schale umfaerben: main (Flaeche), dark (nummerierte Gruppen), line (Wellen-Streifen).
function Common.recolor(model: Model, main: Color3, dark: Color3, line: Color3, lineNeon: boolean?)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local group = part.Name:match("^Egg_(.+)$")
			if group == "egg" or group == nil or group == "core" then
				part.Color = main
			elseif group:match("%d+$") then
				part.Color = dark
			else
				part.Color = line
			end
			part.Material = if lineNeon and group and not group:match("%d+$") and group ~= "egg" and group ~= "core" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

--- Licht von oben links vorne: helle Pixel auf der Lichtseite, dunkle auf der Schattenseite, dazu Sterne/Funkeln.
--- pal = { lit1, lit2, lit3, shade, stars = {Color3}, starCount, starNeon }
function Common.shading(model: Model, origin: CFrame, pal: any, seed: number)
	local PIXEL = Common.PIXEL
	local holder = Common.holder(model, "Shading")
	local light = Vector3.new(-0.55, 0.65, -0.55).Unit
	local rng = Random.new(seed)
	local y = -1.1
	while y < 1.15 do
		local r = Common.radiusAt(y)
		if r > 0.12 then
			local cells = math.max(6, math.floor(2 * math.pi * r / PIXEL))
			for i = 0, cells - 1 do
				local t = (i + rng:NextNumber() * 0.3) / cells * math.pi * 2
				local p, dir = Common.onShell(y, t, 0.012)
				local slope = (Common.radiusAt(y + 0.05) - Common.radiusAt(y - 0.05)) / 0.1
				local normal = (dir - Vector3.new(0, slope, 0)).Unit
				local d = normal:Dot(light) + (rng:NextNumber() - 0.5) * 0.25
				local color
				if d > 0.9 then
					color = pal.lit3
				elseif d > 0.74 then
					color = pal.lit2
				elseif d > 0.52 then
					color = if rng:NextNumber() < 0.6 then pal.lit1 else nil
				elseif d < -0.45 then
					color = if rng:NextNumber() < 0.7 then pal.shade else nil
				end
				if color then
					Common.add(holder, origin, "Secret_px", Vector3.new(PIXEL, PIXEL, PIXEL * 0.6), CFrame.lookAt(p, p + dir), color)
				end
			end
		end
		y += PIXEL
	end
	local stars = pal.stars
	if stars and #stars > 0 then
		for n = 1, pal.starCount or 30 do
			local yy = -0.9 + rng:NextNumber() * 1.95
			local t = rng:NextNumber() * math.pi * 2
			local p, dir = Common.onShell(math.floor(yy / PIXEL + 0.5) * PIXEL, t, 0.03)
			local size = if n % 7 == 0 then PIXEL * 1.2 else PIXEL * 0.7
			Common.add(holder, origin, "Secret_star", Vector3.new(size, size, PIXEL * 0.5), CFrame.lookAt(p, p + dir), stars[n % #stars + 1], nil, if pal.starNeon == false then nil else Enum.Material.Neon)
		end
	end
	return holder
end

--- PointLight an einem Attachment (erst parenten, dann WorldCFrame setzen).
function Common.light(model: Model, origin: CFrame, offset: Vector3, color: Color3, brightness: number, range: number)
	local anchor = model:FindFirstChild("Egg_core", true) or model:FindFirstChildWhichIsA("BasePart", true)
	if anchor == nil then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SecretGlow"
	attachment.Parent = anchor
	attachment.WorldCFrame = origin * CFrame.new(offset)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = attachment
end

--- Farbverlauf: stops = { {t, Color3}, ... } aufsteigend.
function Common.ramp(stops: any, t: number): Color3
	for i = 2, #stops do
		if t <= stops[i][1] then
			local a, b = stops[i - 1], stops[i]
			return a[2]:Lerp(b[2], (t - a[1]) / (b[1] - a[1]))
		end
	end
	return stops[#stops][2]
end

--- Sockel aus Pixel-Saeulen auf einem Raster (in der Mitte hoeher, Rand ausgefranst).
--- opt = { R, P, floor, height, colors = {Color3}, glow = {Color3}, glowChance, seed, name }
function Common.pillarBase(model: Model, origin: CFrame, opt: any): Model
	local holder = Common.holder(model, opt.name or "Base")
	local rng = Random.new(opt.seed or 1)
	local P, R, floor = opt.P or 0.17, opt.R or 1.9, opt.floor or -1.5
	local height = opt.height or 0.5
	for gx = -R, R, P do
		for gz = -R, R, P do
			local r = math.sqrt(gx * gx + gz * gz)
			if r <= R and (r < R * 0.75 or rng:NextNumber() > (r / R - 0.75) * 3.2) then
				local h = (1 - (r / R) ^ 1.4) * height + rng:NextNumber() * 0.1 + 0.04
				local glow = opt.glow and rng:NextNumber() < (opt.glowChance or 0.1)
				local colors = opt.colors
				local color = if glow then opt.glow[rng:NextInteger(1, #opt.glow)] else colors[math.clamp(math.floor(h / height * #colors) + rng:NextInteger(0, 1), 1, #colors)]
				Common.add(holder, origin, "Secret_base", Vector3.new(P, h, P), CFrame.new(gx, floor + h / 2, gz), color, nil, if glow then Enum.Material.Neon else nil)
			end
		end
	end
	return holder
end

--- Bremse fuer Animationen (18.12.2026, gemessen: 5 animierte Eier 56 -> 33 fps): nur jedes zweite Bild und
--- nur wenn die Kamera nah genug ist (Modelle in einem ViewportFrame laufen immer).
local frames = setmetatable({}, { __mode = "k" })
function Common.awake(model: Model): boolean
	local n = (frames[model] or 0) + 1
	frames[model] = n
	if n % 2 == 1 then
		return false
	end
	if model:IsDescendantOf(workspace) then
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - model:GetPivot().Position).Magnitude > 160 * model:GetScale() then
			return false
		end
	end
	return true
end

return Common
