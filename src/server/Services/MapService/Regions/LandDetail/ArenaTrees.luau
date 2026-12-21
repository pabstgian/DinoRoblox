--!strict
-- The trees beyond the arena walls. Build each size / form once and let
-- Trees.build place the clones. The plaza, parks and cliff ledges have their own art.
local ServerStorage = game:GetService("ServerStorage")

local ArenaTrees = {}

type Species = {
	shape: string,
	height: number,
	width: number,
	bark: Color3,
	shade: Color3,
	leaf: Color3,
	tip: Color3,
}

local rgb = Color3.fromHex
local function tree(shape: string, height: number, width: number, wood: string, shadow: string, leaf: string, tip: string): Species
	return {
		shape = shape, height = height, width = width, bark = rgb(wood),
		shade = rgb(shadow), leaf = rgb(leaf), tip = rgb(tip),
	}
end

-- Heights and spreads at scale 1. Upper foliage catches the warm sky,
-- while cooler lower layers keep adjacent trees distinct in sunset light.
local species: { [string]: Species } = {
	SparseConifer = tree("spire", 34, 18, "884D30", "24563F", "568539", "A8C849"),
	Cycad = tree("fan", 27, 28, "8D4E2D", "396846", "89AD38", "E4D75A"),
	TreeFern = tree("fan", 30, 30, "664137", "125C4A", "1AAB69", "80E45A"),
	Araucaria = tree("spire", 36, 20, "644235", "134C44", "219766", "70D958"),
	Ginkgo = tree("fork", 30, 26, "744133", "3D792F", "ADCF31", "FFDA53"),
	Magnolia = tree("fork", 30, 27, "713941", "A43858", "FA7587", "FFD3C3"),
	Sequoia = tree("spire", 36, 19, "713427", "6A2735", "C34529", "FF992E"),
	SnowFir = tree("spire", 34, 19, "644642", "14465B", "2C897D", "EFFBFF"),
	Birch = tree("fork", 31, 25, "DCD2C4", "32718C", "74C1D3", "F7FDFF"),
}

function ArenaTrees.variant(t: any): number
	-- Stable across servers. Changing a tree never advances the terrain RNG.
	return if math.sin(t.x * 2.37 + t.z * 5.13) > 0 then 1 else 2
end

local function grow(model: Model, kind: string, spec: Species, variant: number, lod: string, shadows: boolean): number
	local near, far = lod == "near", lod == "far"
	local snow = kind == "SnowFir" or kind == "Birch"
	local alt = variant == 2
	local height = spec.height * (if alt then 0.91 else 1)
	local width = spec.width * (if alt then 1.04 else 0.94)
	local bark, shade, leaf, tip = spec.bark, spec.shade, spec.leaf, spec.tip
	if alt then
		if kind == "Magnolia" then
			shade, leaf, tip = rgb("984136"), rgb("F47831"), rgb("FFBE58")
		elseif kind == "SparseConifer" or kind == "Cycad" then
			shade, leaf, tip = rgb("55442D"), rgb("9D7127"), rgb("E4A43B")
		else
			leaf = leaf:Lerp(shade, 0.25)
			if not snow then tip = tip:Lerp(leaf, 0.24) end
		end
	end
	if far then
		-- Lower contrast behind the front row, even with fog turned down.
		local haze = if snow then rgb("86B9DB") else rgb("6D8199")
		shade, leaf, tip = shade:Lerp(haze, 0.16), leaf:Lerp(haze, 0.12), tip:Lerp(haze, 0.16)
	end
	local halfLight = leaf:Lerp(tip, 0.5)
	local woodLight = bark:Lerp(rgb("FFC475"), 0.21)
	local count = 0
	local V = Vector3.new

	-- Coordinates use fractions of crown width horizontally and tree height vertically.
	local function pos(x: number, y: number, z: number): Vector3
		return V(x * width, y * height, z * width)
	end
	local function part(name: string, cf: CFrame, size: Vector3, color: Color3, detail: boolean?)
		local p: BasePart = if name == "Needles" then Instance.new("CornerWedgePart") else Instance.new("Part")
		p.Name, p.CFrame, p.Size = name, cf, size
		p.Material, p.Color = Enum.Material.SmoothPlastic, color
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.CastShadow = shadows and near and not detail
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		count += 1
	end
	local function crown(x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, yaw: number?)
		local cf = CFrame.new(pos(x, y, z)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		if spec.shape ~= "spire" then
			cf *= CFrame.Angles(math.rad(if x > 0 then -14 else 12), 0, math.rad(if z > 0 then 16 else -11))
		end
		part("Leaves", cf, pos(w, h, d), color, w < 0.3)
	end
	local function limb(a: Vector3, b: Vector3, girth: number, color: Color3)
		local thickness = girth * height
		local cf = CFrame.lookAt((a + b) * 0.5, b, Vector3.xAxis)
		part("Branch", cf, V(thickness, thickness, (a - b).Magnitude + 0.1), color, true)
	end

	local spire = spec.shape == "spire"
	local fan = spec.shape == "fan" and not (kind == "Cycad" and alt)
	local trunkHeight = if spire then 0.52 elseif fan then 0.76 else 0.66
	local trunkWidth = height * (if kind == "Birch" then 0.069 elseif fan then 0.092 else 0.085)
	-- Extend below the planted pivot to cover uneven terrain on the slopes.
	part("Trunk", CFrame.new(0, height * trunkHeight / 2 - 0.8, 0),
		V(trunkWidth, height * trunkHeight + 1.6, trunkWidth), bark)
	if near then
		for k = 0, 3 do
			local a = math.rad(k * 90 + 14)
			local radius = height * (if k % 2 == 1 then 0.1 else 0.14)
			limb(V(0, height * 0.18, 0), V(radius * math.cos(a), -0.45, radius * math.sin(a)),
				0.055, if k == 0 then woodLight else bark)
		end
		local strip = trunkWidth * 0.27
		part("Bark", CFrame.new(trunkWidth * 0.31, height * 0.25, -trunkWidth * 0.495),
			V(strip, height * 0.39, strip * 0.45), woodLight, true)
	end
	if spire then
		-- Four corner wedges meet at one peak. Stagger the shelves,
		-- keeping the silhouette tapered from every viewing angle.
		local function needles(y: number, heightRatio: number, spread: number, yaw: number, colour: Color3)
			local side = width * spread / 2
			for i = 0, 3 do
				local cf = CFrame.new(pos(0, y + heightRatio * 0.5, 0)) * CFrame.Angles(0, math.rad(yaw + i * 90), 0)
					* CFrame.new(-side * 0.5, 0, side * 0.5)
				part("Needles", cf, V(side, heightRatio * height, side), colour)
			end
		end
		needles(if alt then 0.302 else 0.258, 0.407, 0.899, 12, shade)
		needles(if alt then 0.481 else 0.452, 0.378, 0.703, -7, if snow then halfLight else leaf)
		needles(0.659, 0.341, 0.47, 24, if snow then tip else halfLight)
		if near then
			for i = 0, 3 do
				local a = math.rad(i * 90 + 10)
				local cf = CFrame.new(pos(0.29 * math.sin(a), 0.362 + (i % 2) * 0.036, 0.29 * math.cos(a)))
					* CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(29), 0, math.rad(7))
				part("Bough", cf, pos(0.324, 0.123, 0.393), if snow and i % 2 == 1 then halfLight else leaf)
			end
			for i = 0, 4 do
				local a = math.rad(30 + i * 72)
				local x, z = math.cos(a), math.sin(a)
				local y = 0.3 + 0.046 * (i % 2)
				limb(pos(0, y - 0.126, 0), pos(x * 0.43, y, z * 0.43), 0.04, bark)
				for j = 0, 2 do
					local angle = a + j * 0.35
					local r = 0.43 - j * 0.085
					local cf = CFrame.new(pos(r * math.cos(angle), y + 0.142 * j, r * math.sin(angle)))
						* CFrame.Angles(0, math.pi * 0.5 - angle, 0) * CFrame.Angles(math.rad(31), 0, math.rad(5))
					part("Spray", cf, pos(0.253, 0.084, 0.284), if j == 0 then shade else leaf)
					part("Tips", cf * CFrame.new(pos(0.03, 0.061, -0.033)), pos(0.155, 0.068, 0.189), if snow then tip else halfLight, true)
				end
			end
		end
	elseif fan then
		-- Wide fern fans. Each leaf starts at the centre of the crown.
		crown(0, 0.744, 0, 0.38, 0.154, 0.36, shade)
		crown(-0.013, 0.878, 0.018, 0.255, 0.149, 0.207, tip)
		local blades = if far then 5 elseif near then 10 else 6
		for i = 0, blades - 1 do
			local down = i % 2 == 0
			local a = (i + 0.15) * 2 * math.pi / blades
			local length = if down then 0.52 else 0.45
			local tilt = if down then -21 else 8
			local base = CFrame.new(pos(0, 0.804, 0)) * CFrame.Angles(0, a, 0)
				* CFrame.Angles(math.rad(tilt), 0, 0)
			part("Frond", base * CFrame.new(0, 0, -width * length * 0.5),
				pos(if near then 0.163 else 0.257, 0.098, length), if down then leaf else halfLight)
			if near then
				local elbow = base * CFrame.new(0, 0, -width * (length - 0.032))
				part("Frond", elbow * CFrame.Angles(math.rad(-37), 0, 0) * CFrame.new(0, 0, -width * 0.07),
					pos(0.13, 0.063, 0.16), if down then shade else tip, true)
				part("Fan", base * CFrame.new(pos(0.023, 0.047, -length * 0.47)),
					pos(0.063, 0.046, length * 0.83), if down then halfLight else tip, true)
				if down then
					limb(pos(0, 0.54, 0), (base * CFrame.new(0, 0, -width * 0.32)).Position, 0.04, woodLight)
				end
			end
		end
	else
		-- A spreading asymmetric fork. The larger cap rises off the trunk axis.
		crown(0, 0.613, 0.01, 0.58, 0.181, 0.513, shade)
		crown(-0.185, 0.704, 0.086, 0.51, 0.236, 0.491, leaf, 17)
		crown(0.205, 0.736, -0.078, 0.464, 0.231, 0.449, halfLight, 39)
		crown(0.038, 0.84, 0.03, 0.439, 0.205, 0.414, tip, -13)
		if not far then
			limb(pos(0, 0.294, 0), pos(-0.349, 0.65, 0.127), 0.054, bark)
			limb(pos(0, 0.34, 0), pos(0.313, 0.66, -0.15), 0.048, woodLight)
			crown(-0.082, 0.719, -0.296, 0.415, 0.208, 0.316, leaf, -14)
			crown(-0.239, 0.835, 0.124, 0.344, 0.146, 0.41, halfLight, 10)
		end
		if near then
			for i = 0, 6 do
				local a = i * 2 * math.pi / 7
				local x, z = math.cos(a), math.sin(a)
				local y = 0.624 + (i % 3) * 0.06
				limb(pos(0, 0.43, 0), pos(x * 0.38, y, z * 0.38), 0.038, bark)
				crown(x * 0.39, y, z * 0.39, 0.257, 0.175, 0.276, if i % 2 == 1 then shade else leaf)
				crown(x * 0.38, y + 0.094, z * 0.38, 0.198, 0.096, 0.212, if snow then tip else halfLight)
				crown(x * 0.488, y + 0.05, z * 0.488, 0.098, 0.085, 0.119, tip, 20)
				crown(x * 0.26, y + 0.151, z * 0.26, 0.197, 0.10, 0.158, tip, -23)
			end
		end
	end
	return count
end

function ArenaTrees.make(kind: string, variant: number, scale: number, lod: string, shadows: boolean): (Model?, number)
	local spec = species[kind]
	if not spec then return nil, 0 end
	local model = Instance.new("Model")
	model.Name = `Tree_{kind}_{variant}_{lod}`
	model:SetAttribute("Lod", lod)
	model:SetAttribute("MeshSlot", `Tree{kind}`)
	local n = 0
	-- The skyline solids are baked once in Studio. A clean Rojo project can
	-- still render the same shapes from the primitives, within Trees.fit's cap.
	if lod == "far" or (lod == "mid" and spec.shape == "spire") then
		local assets = ServerStorage:FindFirstChild("MapModels")
		local library = assets and assets:FindFirstChild("ArenaTreeModels")
		local solid = library and library:FindFirstChild(`{kind}_{variant}`)
		if solid and solid:IsA("UnionOperation") then
			solid:Clone().Parent = model
			n = 1
		end
	end
	if n == 0 then n = grow(model, kind, spec, variant, lod, shadows) end
	model.WorldPivot = CFrame.identity
	model:ScaleTo(scale)
	return model, n
end

return ArenaTrees
