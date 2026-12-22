--!strict
--[[
	KrampusForm – Aussehen des Weihnachts-Bosses der Drachenwelt "Krampus Dragon King" (Christmas.dragonBoss, 22.12.2026).

	Wird von Raids/Boss.luau benutzt (forms.KrampusDragon). Grundkörper ist das Drachen-Modell "Blackgate" (vierbeinig, grosse
	Flügel); Zinnen, Hörner und Gitter fallen weg, dafür kommen Krampus-Hörner, Eisenkrone, Zottelfell, Zunge, Ketten,
	Glocken, der Kohlenkorb auf dem Rücken, Eis und Glut. Alle Lagen stehen in Ruhe-Koordinaten (scale 1, Kopf nach -Z).
	Jedes Teil hängt an einem Gelenk-Teil und macht so alle Animationen mit. Am Handy fallen Kleinteile weg.
]]
local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any

local KrampusForm = {}

local rgb = Color3.fromRGB
local v = Vector3.new
local cfn = CFrame.new
local rad = math.rad
local neon = Enum.Material.Neon
local metal = Enum.Material.Metal
local plain = Enum.Material.SmoothPlastic

local GOLD, GOLD_DARK = rgb(255, 190, 48), rgb(196, 128, 22)
local IRON, IRON_LIT = rgb(92, 96, 116), rgb(176, 182, 204)
local HORN, HORN_LIT = rgb(74, 56, 58), rgb(136, 104, 92)
local FUR, FUR_LIT = rgb(58, 38, 42), rgb(112, 70, 62)
local ICE, ICE_LIT = rgb(120, 206, 255), rgb(222, 246, 255)
local EMBER, FLAME = rgb(255, 92, 22), rgb(255, 176, 40)
local RED, RED_DARK = rgb(206, 24, 38), rgb(140, 12, 26)
local WOOD, WOOD_DARK = rgb(98, 60, 36), rgb(66, 40, 28)
local SNOW = rgb(244, 248, 252)

local function Rx(deg: number): CFrame
	return CFrame.Angles(rad(deg), 0, 0)
end
local function Ry(deg: number): CFrame
	return CFrame.Angles(0, rad(deg), 0)
end
local function Rz(deg: number): CFrame
	return CFrame.Angles(0, 0, rad(deg))
end

-- Teile von Blackgate, die der Krampus nicht trägt: Zinnen, alte Hörner, Fallgitter, Flügelkrallen, Säume, Schwanz-Schlüssel
local DROP = { "^hsy", "^hsz", "^hgv", "^hgw", "^hgx", "^ho[LR]", "^hs[LR]$", "^z[ijn]%d", "^wcl", "^bs[LR]", "^tp%d", "^st[LR]%d", "^su[LR]%d" }

local function partName(p: Instance): string
	return tostring(p:GetAttribute("PartName") or p.Name)
end

--- Alte Zierteile weg, Glut in Bauch und Augen (nach dem allgemeinen Anstrich von Boss.luau).
function KrampusForm.paint(model: Model)
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") or p:GetAttribute("FaceInk") then
			continue
		end
		local name = partName(p)
		local gone = false
		for _, pattern in DROP do
			if name:match(pattern) then
				gone = true
				break
			end
		end
		if gone then
			if p:GetAttribute("PartName") then
				p.Transparency = 1 -- Gelenk-Teil: muss bleiben
				p.CastShadow = false
			else
				p:Destroy()
			end
		elseif name:match("^hey[LR]$") then
			p.Color = FLAME
			p.Material = neon
			p.Size = v(p.Size.X * 1.1, p.Size.Y * 1.3, p.Size.Z * 1.3)
		elseif name:match("^hpu[LR]$") then
			p.Size = v(p.Size.X * 1.1, p.Size.Y * 1.3, p.Size.Z * 0.7)
		elseif name:match("^tb[13]$") or name:match("^neu[13]$") or name:match("^tau[02]$") or name:match("^hnos") or name == "hgm" then
			p.Color = EMBER
			p.Material = neon
		elseif name:match("^[lv]cl[LR]") then
			p.Color = IRON_LIT
		elseif name:match("^hbt$") then
			p.Color = rgb(226, 30, 58)
		end
	end
end

function KrampusForm.sculpt(model: Model, scale: number, forceLite: boolean?)
	local lite = if forceLite ~= nil then forceLite else DeviceMode.isPhone()
	local origin = model:GetPivot()

	local function add(joint: string, name: string, p: any, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): BasePart
		local carrier = model:FindFirstChild(joint) :: BasePart
		p.Name = name
		p.Size = size * scale
		p.CFrame = origin * (cf.Rotation + cf.Position * scale)
		p.Material = material or plain
		p.Color = color
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = material ~= neon and size.Magnitude > 1
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local weld = Instance.new("Weld")
		weld.Part0 = carrier
		weld.Part1 = p
		weld.C0 = carrier.CFrame:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Parent = model
		return p
	end

	local function box(joint: string, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): BasePart
		return add(joint, name, Instance.new("Part"), cf, size, color, material)
	end

	local function ball(joint: string, name: string, at: Vector3, d: number, color: Color3, material: Enum.Material?): BasePart
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		return add(joint, name, p, cfn(at), Vector3.one * d, color, material)
	end

	local function along(a: Vector3, b: Vector3): CFrame
		local up = if math.abs((b - a).Unit.Y) > 0.92 then Vector3.zAxis else Vector3.yAxis
		return CFrame.lookAt((a + b) / 2, b, up)
	end

	local function bar(joint: string, name: string, a: Vector3, b: Vector3, w: number, h: number, color: Color3, material: Enum.Material?): BasePart
		return box(joint, name, along(a, b), v(w, h, (b - a).Magnitude), color, material)
	end

	-- Zacke mit echter Spitze bei b (zwei Eck-Keile nebeneinander, Apex des Eck-Keils: +X, +Y, -Z)
	local function shard(joint: string, name: string, a: Vector3, b: Vector3, r: number, lit: Color3, dark: Color3, glow: boolean?)
		local cf = along(a, b) * Rx(-90) * cfn(0, 0, -r * 0.4)
		local size = v(r, (b - a).Magnitude, r)
		for i = 0, 1 do
			add(joint, name, Instance.new("CornerWedgePart"), cf * Ry(i * 90) * cfn(-r / 2, 0, r / 2), size, if i == 0 then lit else dark, if glow then neon else nil)
		end
	end

	-- Kette aus Klotz-Gliedern entlang einer Punktreihe
	local function chain(joint: string, points: { Vector3 }, s: number)
		local n = 0
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local links = math.max(1, math.floor((b - a).Magnitude / (s * (if lite then 1.5 else 0.95)) + 0.5))
			for k = 0, links - 1 do
				local p, q = a:Lerp(b, k / links), a:Lerp(b, (k + 1) / links)
				n += 1
				box(joint, "Chain", along(p, q) * Rz(if n % 2 == 0 then 0 else 90), v(s * 0.72, s * 0.3, (q - p).Magnitude * 1.22), if n % 2 == 0 then IRON_LIT else IRON, metal)
			end
		end
	end

	local function bell(joint: string, at: Vector3, d: number)
		ball(joint, "Bell", at, d, GOLD, metal)
		box(joint, "BellRim", cfn(at - v(0, d * 0.08, 0)), v(d * 1.02, d * 0.18, d * 1.02) * 0.98, GOLD_DARK, metal)
		if not lite then
			box(joint, "BellSlot", cfn(at - v(0, d * 0.3, 0)), v(d * 0.16, d * 0.42, d * 0.94), rgb(30, 20, 16))
			box(joint, "BellTop", cfn(at + v(0, d * 0.54, 0)), v(d * 0.24, d * 0.22, d * 0.24), GOLD_DARK, metal)
		end
	end

	-- Grosse Krampus-Hörner: dicke Glieder mit Wülsten, Glutrissen vorn und glühender Spitze
	local function horn(points: { Vector3 }, widths: { number }, cracks: boolean)
		for i = 1, #points - 2 do
			local a, b, w = points[i], points[i + 1], widths[i]
			local cf, long = along(a, b), (b - a).Magnitude
			box("Head", "KrampusHorn", cf, v(w, w, long * 1.12), if i % 2 == 1 then HORN else rgb(86, 66, 66))
			box("Head", "HornRidge", cf * cfn(0, 0, -long * 0.42), v(w * 1.16, w * 1.16, long * 0.17), HORN_LIT)
			if not lite then
				box("Head", "HornRidge", cf * cfn(0, 0, long * 0.05), v(w * 1.1, w * 1.1, long * 0.12), HORN_LIT)
			end
			if cracks then
				box("Head", "HornEmber", cf, v(w * 0.22, w * 1.2, long * 0.7), if i % 2 == 1 then EMBER else FLAME, neon)
			end
		end
		local n = #points
		shard("Head", "HornTip", points[n - 1], points[n], widths[n - 1] * 0.95, FLAME, EMBER, true)
	end

	for _, k in { -1, 1 } do
		horn({ v(k * 0.62, 7.05, -4.15), v(k * 1.3, 7.75, -3.85), v(k * 2.05, 8.6, -3.4), v(k * 2.5, 9.7, -3.1), v(k * 2.4, 10.8, -3.25), v(k * 1.8, 11.9, -3.9) },
			{ 0.9, 0.78, 0.63, 0.48, 0.34 }, true)
		-- Widderhorn um die Wange
		horn({ v(k * 0.85, 6.9, -3.95), v(k * 1.5, 6.95, -3.45), v(k * 1.85, 6.35, -3.15), v(k * 1.8, 5.7, -3.5), v(k * 1.6, 5.45, -4.35) }, { 0.52, 0.44, 0.36, 0.27 }, false)
		-- Glocke am Horn
		chain("Head", { v(k * 2.15, 8.35, -3.4), v(k * 2.15, 7.6, -3.4) }, 0.2)
		bell("Head", v(k * 2.15, 7.3, -3.4), 0.56)
		-- böse Braue mit Eis
		box("Head", "Brow", cfn(k * 0.94, 6.98, -5.2) * Rx(-17), v(0.36, 0.28, 1.3), HORN)
		shard("Head", "BrowIce", v(k * 0.85, 7.0, -4.7), v(k * 1.25, 7.55, -4.35), 0.24, ICE_LIT, ICE)
		-- Glutriss neben der Schnauze
		bar("Head", "SnoutEmber", v(k * 0.77, 6.5, -5.7), v(k * 0.77, 6.36, -6.5), 0.07, 0.1, EMBER, neon)
	end

	-- gesprengter Maulkorb-Reif, darüber Eisdornen auf dem Nasenrücken
	box("Head", "Muzzle", cfn(0, 6.3, -6.85), v(1.66, 1.02, 0.3), IRON, metal)
	box("Head", "MuzzleRim", cfn(0, 6.3, -6.85), v(1.7, 1.06, 0.1), GOLD, metal)
	for i, e in { { -7.45, 1.05 }, { -6.95, 0.75 }, { -6.4, 0.55 } } do
		if not lite or i == 1 then
			shard("Head", "NoseIce", v(0, 6.72, e[1]), v(0, 6.72 + e[2], e[1] - 0.12), 0.3 + 0.12 * e[2], ICE_LIT, ICE)
		end
	end

	-- Eisenkrone mit rotem Juwel und glühenden Zacken
	box("Head", "CrownBand", cfn(0, 7.26, -4.55), v(1.5, 0.36, 1.3), IRON, metal)
	box("Head", "CrownRim", cfn(0, 7.12, -4.55), v(1.6, 0.12, 1.4), GOLD, metal)
	box("Head", "CrownRim", cfn(0, 7.44, -4.55), v(1.58, 0.1, 1.38), GOLD, metal)
	box("Head", "CrownGem", cfn(0, 7.3, -5.22) * Rz(45), v(0.36, 0.36, 0.16), rgb(255, 34, 48), neon)
	for _, e in { { 0, -5.12, 1.25 }, { -0.42, -5.1, 0.85 }, { 0.42, -5.1, 0.85 }, { -0.68, -4.75, 1 }, { 0.68, -4.75, 1 }, { 0, -4.0, 0.9 } } do
		local x, z, h = e[1], e[2], e[3]
		shard("Head", "CrownSpike", v(x, 7.42, z), v(x * 1.25, 7.42 + h, z + 0.1), 0.26, if x == 0 then GOLD else IRON_LIT, if x == 0 then GOLD_DARK else IRON)
	end

	-- lange Krampus-Zunge mit gespaltener Spitze
	local tongue = { v(0, 5.08, -6.2), v(0.03, 4.9, -6.95), v(0.08, 4.3, -7.35), v(0.02, 3.5, -7.4), v(-0.12, 2.85, -7.2) }
	for i = 1, 4 do
		bar("Jaw", "Tongue", tongue[i], tongue[i + 1] + (tongue[i + 1] - tongue[i]).Unit * 0.06, 0.62 - 0.07 * i, 0.16, if i % 2 == 0 then rgb(236, 36, 66) else rgb(206, 22, 50))
	end
	for _, k in { -1, 1 } do
		shard("Jaw", "Tongue", v(-0.12 + k * 0.08, 2.87, -7.2), v(-0.14 + k * 0.3, 2.3, -7.05), 0.18, rgb(236, 36, 66), rgb(206, 22, 50))
	end

	-- Ziegenbart, vereist
	for i, e in { { 0, -6.45, 1.9 }, { -0.36, -6.3, 1.45 }, { 0.36, -6.3, 1.45 }, { -0.2, -5.9, 1.6 }, { 0.2, -5.9, 1.6 }, { -0.5, -5.6, 1.05 }, { 0.5, -5.6, 1.05 } } do
		if lite and i > 5 then
			break
		end
		local y = 4.55 + (-6.45 - e[2]) * -0.55
		local a = v(e[1], y, e[2])
		shard("Jaw", "Beard", a, a + v(e[1] * 0.3, -e[3], 0.35), 0.36, if i % 3 == 0 then ICE_LIT else FUR_LIT, if i % 3 == 0 then ICE else FUR)
	end

	-- Zottelmähne in Ringen um den Hals (vorne frei, dort glüht der Bauch)
	local rng = Random.new(12)
	local rings = {
		{ "Neck2", v(0, 6.0, -3.95), 0.62, 0.95 }, { "Neck2", v(0, 5.5, -3.65), 0.64, 1.1 }, { "Neck2", v(0, 4.95, -3.42), 0.68, 1.25 },
		{ "Neck", v(0, 4.5, -3.1), 0.74, 1.4 }, { "Body", v(0, 4.1, -2.55), 0.95, 1.5 },
	} :: { any }
	for row, e in rings do
		if lite and row % 2 == 0 then
			continue
		end
		local joint: string, c: Vector3, r: number, long: number = e[1], e[2], e[3], e[4]
		local n = if lite then 5 else 9
		for i = 0, n - 1 do
			local a = rad(-118 + 236 * i / (n - 1) + (row % 2) * 9)
			local side = v(math.sin(a), math.cos(a) * 0.55, math.cos(a) * 0.8) -- 0 Grad = Nacken (oben hinten)
			local p = c + side * r * 0.85
			local q = p + side * long * 0.55 + v(0, -0.28, 0.42) * long * rng:NextNumber(0.85, 1.15)
			local frost = (i + row * 2) % 5 == 0
			shard(joint, "Mane", p, q, 0.52, if frost then ICE_LIT elseif i % 2 == 0 then FUR_LIT else rgb(132, 30, 38), if frost then ICE else FUR)
		end
	end

	-- Eisenring um den Hals mit grosser Glocke
	local collar = cfn(0, 4.3, -2.98) * Rx(46)
	box("Neck", "Collar", collar, v(1.86, 1.86, 0.36), IRON, metal)
	box("Neck", "CollarRim", collar, v(1.92, 1.92, 0.12), GOLD, metal)
	chain("Neck", { v(0, 3.75, -3.85), v(0, 3.4, -4.05) }, 0.26)
	bell("Neck", v(0, 2.98, -4.1), 0.92)

	-- Ketten kreuzweise über Schultern und Flanken
	for _, k in { -1, 1 } do
		chain("Body", { v(k * 1.02, 4.1, -3.05), v(k * 0.95, 3.3, -3.3), v(k * 0.6, 2.7, -3.2), v(0, 2.42, -3.0) }, 0.36)
		chain("Body", { v(0, 4.05, 0.62), v(k * 0.75, 3.95, 0.5), v(k * 1.15, 3.5, 0.0), v(k * 1.3, 3.4, -0.85), v(k * 1.25, 3.95, -1.6) }, 0.36)
		box("Body", "ChainPlate", cfn(k * 1.34, 3.4, -0.85) * Rx(45), v(0.24, 0.66, 0.66), IRON_LIT, metal)
		box("Body", "ChainGem", cfn(k * 1.44, 3.4, -0.85) * Rx(45), v(0.16, 0.36, 0.36), EMBER, neon)

		-- Schulterpanzer mit Eiszacken
		for i = 0, 1 do
			local at = cfn(k * (1.12 + 0.12 * i), 4.15 - 0.62 * i, -2.25) * Rz(-k * (32 + 24 * i))
			box("Body", "Pauldron", at, v(0.32, 0.86, 1.25), rgb(126, 16, 28))
			box("Body", "PauldronRim", at * cfn(k * 0.03, -0.34, 0), v(0.34, 0.14, 1.3), GOLD, metal)
		end
		for i, e in { { -2.65, 1.1 }, { -2.2, 1.45 }, { -1.75, 1.1 } } do
			shard("Body", "ShoulderIce", v(k * 1.2, 4.15, e[1]), v(k * (1.2 + e[2] * 0.8), 4.15 + e[2] * 0.75, e[1] + 0.3), 0.36, ICE_LIT, if i == 2 then ICE else rgb(70, 160, 226))
		end

		-- gesprengte Fesseln an allen vier Beinen
		local s = if k < 0 then "L" else "R"
		local front, back = v(k * 1.16, 1.12, -1.84), v(k * 1.18, 1.55, 0.9)
		box("FrontLower" .. s, "Shackle", cfn(front) * Rx(24), v(1, 0.42, 1), IRON, metal)
		box("FrontLower" .. s, "ShackleRim", cfn(front) * Rx(24), v(1.06, 0.12, 1.06), IRON_LIT, metal)
		chain("FrontLower" .. s, { front + v(k * 0.55, 0, 0), front + v(k * 0.72, -0.8, -0.1) }, 0.3)
		box("LegLower" .. s, "Shackle", cfn(back) * Rx(-66), v(1.02, 0.42, 1.02), IRON, metal)
		chain("LegLower" .. s, { back + v(k * 0.55, 0, 0), back + v(k * 0.74, -1.1, 0.2) }, 0.3)

		-- Zotteln an den Schenkeln, Glutzeichen
		for i = 0, (if lite then 1 else 3) do
			local p = v(k * 1.5, 2.75 - 0.3 * (i % 2), 0.05 + i * 0.36)
			shard("LegUpper" .. s, "Mane", p, p + v(k * 0.32, -0.85, 0.4), 0.46, if i == 2 then ICE_LIT else FUR_LIT, if i == 2 then ICE else FUR)
			local q = v(k * 1.55, 2.7 - 0.3 * (i % 2), -2.5 + i * 0.34)
			shard("FrontUpper" .. s, "Mane", q, q + v(k * 0.3, -0.85, 0.35), 0.44, if i == 1 then ICE_LIT else FUR_LIT, if i == 1 then ICE else FUR)
		end
	end

	-- Kohlenkorb auf dem Rücken: Latten, Eisenreifen, glühende Kohlen, Birkenruten und ein gestohlenes Geschenk
	local basket = cfn(0, 4.75, -0.35) * Rx(-9)
	local bw, bh, bd = 1.72, 1.5, 1.5
	box("Body", "Basket", basket, v(bw * 0.9, bh, bd * 0.9), WOOD_DARK)
	for i = -2, 2 do
		for _, k in { -1, 1 } do
			if lite and i % 2 ~= 0 then
				continue
			end
			box("Body", "BasketSlat", basket * cfn(i * 0.35, 0, k * bd * 0.47), v(0.25, bh * 1.02, 0.12), WOOD)
			box("Body", "BasketSlat", basket * cfn(k * bw * 0.47, 0, i * 0.3), v(0.12, bh * 1.02, 0.22), WOOD)
		end
	end
	for _, y in { -0.5, 0.12, 0.7 } do
		box("Body", "BasketHoop", basket * cfn(0, y, 0), v(bw * 1.04, 0.16, bd * 1.05), if y > 0.5 then IRON_LIT else IRON, metal)
	end
	local coals = { v(-0.45, 0.85, -0.35), v(0.1, 0.95, -0.4), v(0.5, 0.82, -0.2), v(-0.2, 1.05, 0.05), v(0.35, 1.0, 0.3), v(-0.5, 0.85, 0.35), v(0.02, 0.9, 0.5), v(0.12, 1.25, -0.05) }
	for i, c in coals do
		local hot = i % 2 == 0
		box("Body", "Coal", basket * cfn(c) * CFrame.Angles(i, i * 2.1, i * 0.7), Vector3.one * (0.5 + 0.06 * (i % 3)), if hot then (if i % 4 == 0 then FLAME else EMBER) else rgb(26, 22, 28), if hot then neon else nil)
	end
	for i = 0, (if lite then 2 else 6) do
		local a = basket * v(-0.45 + 0.05 * i, 0.6, 0.45)
		local b = basket * v(-1.3 + 0.24 * i, 2.75 + 0.3 * (i % 3), 1.05 + 0.12 * (i % 2))
		bar("Body", "BirchRod", a, b, 0.1, 0.1, if i % 2 == 0 then rgb(206, 196, 184) else WOOD)
		if not lite then
			bar("Body", "BirchRod", a:Lerp(b, 0.62), a:Lerp(b, 0.62) + v(if i % 2 == 0 then 0.35 else -0.35, 0.7, 0.1), 0.07, 0.07, WOOD)
		end
	end
	local gift = basket * cfn(0.42, 1.38, 0.12) * CFrame.Angles(0.25, 0.5, -0.3)
	box("Body", "Gift", gift, Vector3.one * 0.72, rgb(26, 132, 66))
	box("Body", "GiftRibbon", gift, v(0.75, 0.74, 0.16), RED)
	box("Body", "GiftRibbon", gift, v(0.16, 0.74, 0.75), RED)

	-- Rückenzacken: Obsidian mit Glutkern, dazwischen Eis
	local ridge = {
		{ "Body", v(0, 3.75, 0.95), 1.5 }, { "Tail1", v(0, 3.3, 1.75), 1.45 }, { "Tail1", v(0, 2.95, 2.45), 1.3 }, { "Tail2", v(0, 2.65, 3.15), 1.15 },
		{ "Tail3", v(0, 2.45, 3.95), 1 }, { "Tail3", v(0, 2.42, 4.6), 0.85 },
	} :: { any }
	for i, e in ridge do
		local joint: string, c: Vector3, h: number = e[1], e[2], e[3]
		shard(joint, "Ridge", c, c + v(0, h, h * 0.45), 0.42 + 0.1 * h, rgb(44, 40, 54), rgb(24, 22, 30))
		bar(joint, "RidgeEmber", c + v(0, 0.02, -0.12), c + v(0, h * 0.5, h * 0.12), 0.2, 0.26, if i % 2 == 0 then FLAME else EMBER, neon)
		if not lite then
			for _, k in { -1, 1 } do
				shard(joint, "RidgeIce", c - v(0, 0.12, 0), c + v(k * h * 0.62, h * 0.55, h * 0.35), 0.28 + 0.05 * h, ICE_LIT, ICE)
			end
		end
	end

	-- Schwanz: Kette mit Kohlen-Morgenstern, Eiszacken und Glocken
	local e = v(0, 2.95, 6.75)
	bar("Tail4", "MaceStem", v(0, 2.5, 5.5), e, 0.34, 0.34, IRON, metal)
	ball("Tail4", "CoalMace", e, 1.5, rgb(28, 24, 32))
	box("Tail4", "MaceEmber", cfn(e) * CFrame.Angles(0.4, 0.3, 0.7), v(1.5, 0.16, 0.6), EMBER, neon)
	box("Tail4", "MaceEmber", cfn(e) * CFrame.Angles(0.4, 0.3, 2.2), v(1.5, 0.16, 0.6), FLAME, neon)
	box("Tail4", "MaceBand", cfn(e), v(1.36, 1.36, 0.24), IRON_LIT, metal)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local d = v(math.cos(a), math.sin(a), 0)
		shard("Tail4", "MaceIce", e + d * 0.62, e + d * (if i % 2 == 0 then 1.65 else 1.35), 0.32, ICE_LIT, ICE)
	end
	shard("Tail4", "MaceIce", e + v(0, 0, 0.6), e + v(0, 0.1, 1.75), 0.38, ICE_LIT, ICE)
	for _, k in { -1, 1 } do
		bell("Tail2", v(k * 0.62, 2.0, 3.4), 0.42)
	end

	-- Flügel: Glutadern auf den Fingern, Eisklingen als Verlängerung, Glocke am Knick
	for _, p in model:GetChildren() do
		local finger = p.Name:match("^wfi([LR])%d$")
		if not finger or not p:IsA("BasePart") then
			continue
		end
		local rel = origin:ToObjectSpace(p.CFrame)
		local cf, long = rel.Rotation + rel.Position / scale, p.Size.Z / scale
		local knuckle = v(if finger == "L" then -4.41 else 4.41, 7.499, -1.836)
		local near, far = cf * v(0, 0, long / 2), cf * v(0, 0, -long / 2)
		if (near - knuckle).Magnitude > (far - knuckle).Magnitude then
			near, far = far, near
		end
		local dir = (far - near).Unit
		local joint = "WingTip" .. finger
		bar(joint, "WingEmber", near:Lerp(far, 0.12), near:Lerp(far, 0.8), 0.31, 0.1, EMBER, neon)
		shard(joint, "WingIce", far - dir * 0.35, far + dir * 1.5, 0.42, ICE_LIT, ICE)
	end
	for _, k in { -1, 1 } do
		local joint = if k < 0 then "WingTipL" else "WingTipR"
		box(joint, "WingShackle", cfn(k * 4.41, 7.5, -1.84) * Rz(k * 30), v(0.8, 0.8, 0.4), IRON, metal)
		chain(joint, { v(k * 4.35, 7.2, -2.0), v(k * 4.35, 6.5, -2.05) }, 0.22)
		bell(joint, v(k * 4.35, 6.18, -2.05), 0.6)
	end

	-- Beute: eine kleine Weihnachtsmütze hängt am linken Horn
	local hat = cfn(-2.5, 9.75, -3.1) * Rz(14)
	box("Head", "TrophyFur", hat, v(0.98, 0.3, 0.98), SNOW)
	local m = hat * cfn(0, 0.12, 0)
	for i, w in { 0.78, 0.6, 0.42 } do
		m = m * Rz(18) * cfn(0, 0.2, 0)
		box("Head", "TrophyHat", m, v(w, 0.5, w), if i % 2 == 1 then RED else RED_DARK)
		m = m * cfn(0, 0.2, 0)
	end
	ball("Head", "TrophyBall", (m * cfn(0, 0.12, 0)).Position, 0.44, SNOW)

	KrampusForm.aura(model, scale, lite)
end

--[[
	Eigene Aura: Glut steigt aus Korb und Leib, Schnee fällt um ihn, heisser Atem, Augenlicht. Nur Roblox-eigene Texturen.
]]
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function seq(...: { number }): NumberSequence
	local points = {}
	for i, p in { ... } do
		points[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(points)
end

function KrampusForm.aura(model: Model, scale: number, lite: boolean)
	local function emitter(joint: string, props: { [string]: any })
		local host = model:FindFirstChild(joint)
		if not host then
			return
		end
		local em = Instance.new("ParticleEmitter")
		em.Name = "KrampusAura"
		for key, value in props do
			(em :: any)[key] = value
		end
		em.Rate *= if lite then 0.5 else 1
		em.Parent = host
	end
	local u = scale
	local fade = seq({ 0, 1 }, { 0.15, 0.1 }, { 0.7, 0.3 }, { 1, 1 })
	emitter("Body", {
		Texture = GLOW, Color = ColorSequence.new(rgb(255, 60, 24)), Rate = 2, Lifetime = NumberRange.new(1.4, 1.8), Speed = NumberRange.new(0),
		Size = seq({ 0, 6 * u }, { 1, 8 * u }), Transparency = seq({ 0, 1 }, { 0.4, 0.82 }, { 1, 1 }), LockedToPart = true, ZOffset = -3 * u, LightEmission = 1,
	})
	for i, color in { EMBER, FLAME, rgb(200, 240, 255) } do
		emitter(if i == 3 then "Tail1" else "Body", {
			Texture = SPARK, Color = ColorSequence.new(color), Rate = 9, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(1.4 * u, 3 * u),
			Size = seq({ 0, 0 }, { 0.25, 0.5 * u }, { 1, 0 }), Transparency = fade, SpreadAngle = Vector2.new(180, 180), Acceleration = v(0, (if i == 3 then -1.2 else 2) * u, 0),
			RotSpeed = NumberRange.new(-120, 120), Rotation = NumberRange.new(0, 360), LightEmission = 1, Drag = 0.4,
		})
	end
	emitter("Jaw", {
		Texture = SMOKE, Color = ColorSequence.new(rgb(255, 150, 70), rgb(70, 60, 74)), Rate = 7, Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(2.2 * u, 3.4 * u),
		Size = seq({ 0, 0.4 * u }, { 1, 1.7 * u }), Transparency = seq({ 0, 0.6 }, { 1, 1 }), EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(12, 12),
		Acceleration = v(0, 0.8 * u, 0), LightEmission = 0.5,
	})
	if not lite then
		local light = Instance.new("PointLight")
		light.Name = "KrampusAura"
		light.Color = FLAME
		light.Brightness = 1.6
		light.Range = math.min(60, 9 * u)
		light.Shadows = false
		light.Parent = model:FindFirstChild("Head")
	end
end

return KrampusForm
