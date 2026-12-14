--!nonstrict
--[[
	ParkController/Tycoon – Kulisse des Parks zum Ausbauen (14.12.2026, Wunsch des Nutzers).

	Baut lokal (wie Scenery) alles, was zum Ausbau-Stand gehört: Bäume, Büsche, Blumen und Steine der gekauften
	Fläche, das Gehege (Holzpflöcke, Holzzaun, Steinmauer, Elektrozaun), das Wasserbecken (Tümpel bis Wasserfall),
	die Eiszeit-Ecke (Schneefleck bis Gletscher mit Polarlicht) und die Pflöcke der nächsten Erweiterung.
	Den Stand liest es aus den Attributen des Parzellen-Modells (ParkService/Tycoon). Bei einem Kauf wird nur der
	betroffene Teil neu gebaut und wächst aus dem Boden.

	Terrain (Gras, Erde, Wasser, Schnee, Eis, Felswand) baut der Server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ParkConfig = require(ConfigFolder:WaitForChild("Park"))
local T = require(ConfigFolder:WaitForChild("ParkTycoon"))

local Tycoon = {}

local M = Enum.Material
local rgb = Color3.fromRGB

local C = {
	trunk = rgb(112, 76, 48), trunkDark = rgb(84, 56, 36),
	leaf = { rgb(86, 160, 58), rgb(70, 142, 50), rgb(108, 178, 64), rgb(58, 124, 46), rgb(124, 190, 72) },
	pine = { rgb(44, 104, 62), rgb(38, 92, 56), rgb(54, 116, 68) },
	rock = rgb(128, 128, 122), rockDark = rgb(96, 98, 96), moss = rgb(92, 140, 60),
	flowers = { rgb(255, 92, 120), rgb(255, 210, 60), rgb(250, 250, 255), rgb(170, 110, 255), rgb(255, 150, 60) },
	wood = rgb(150, 104, 64), woodLight = rgb(180, 132, 84), woodDark = rgb(102, 70, 44), rope = rgb(206, 178, 120),
	stone = rgb(150, 146, 136), stoneDark = rgb(112, 108, 100), slate = rgb(84, 88, 94),
	steel = rgb(150, 156, 162), steelDark = rgb(70, 76, 82), wire = rgb(110, 240, 255), warnYellow = rgb(255, 204, 40), warnBlack = rgb(30, 30, 30),
	reed = rgb(122, 160, 70), cattail = rgb(110, 72, 44), lily = rgb(92, 170, 70), lotus = rgb(255, 140, 190),
	waterfall = rgb(170, 225, 255), foam = rgb(240, 250, 255),
	snow = rgb(245, 250, 255), ice = rgb(170, 220, 245), iceDeep = rgb(110, 180, 230), crystal = rgb(150, 230, 255),
	flag = rgb(255, 120, 40),
}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

function Tycoon.new(plotIndex: number, parent: Instance, isMine: boolean)
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local self = {}
	local alive = true
	local folder = Instance.new("Folder")
	folder.Name = "Tycoon"
	folder.Parent = parent

	local groups: { [string]: Folder } = {}
	local keys: { [string]: string } = {}
	local tokens: { [string]: number } = {}
	local anim = { beacons = {}, wires = {}, floes = {}, aurora = {}, streaks = {}, foam = {}, lamps = {} }
	local clock = 0
	local built = 0

	-- Alle Höhen relativ zur sichtbaren Bodenhöhe des Terrains
	local G = T.groundY
	local WL = -G -- Wasseroberfläche relativ zum Boden
	local function W(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y + G, z)
	end

	local function part(p: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, o: any?): BasePart
		o = o or {}
		local inst = Instance.new(o.class or "Part")
		inst.Anchored = true
		inst.CanCollide = o.collide == true
		inst.CanQuery = false
		inst.CanTouch = false
		inst.CastShadow = o.shadow == true
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
		if o.shape then
			inst.Shape = o.shape
		end
		inst.Size = size
		inst.CFrame = cf
		inst.Color = color
		inst.Material = material or M.SmoothPlastic
		inst.Transparency = o.transparency or 0
		if o.reflectance then
			inst.Reflectance = o.reflectance
		end
		inst.Name = o.name or "Part"
		inst.Parent = p
		built += 1
		if built % 160 == 0 then
			task.wait()
		end
		return inst
	end
	local function ball(p, d: number, cf: CFrame, color, material, o)
		o = o or {}
		o.shape = Enum.PartType.Ball
		return part(p, Vector3.new(d, d, d), cf, color, material, o)
	end
	local function cyl(p, r: number, h: number, cf: CFrame, color, material, o)
		-- stehender Zylinder (Achse = Y)
		o = o or {}
		o.shape = Enum.PartType.Cylinder
		return part(p, Vector3.new(h, r * 2, r * 2), cf * CFrame.Angles(0, 0, math.rad(90)), color, material, o)
	end
	--- Stab von a nach b (Welt-Positionen), rund.
	local function rod(p, a: Vector3, b: Vector3, r: number, color, material, o)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		o = o or {}
		o.shape = Enum.PartType.Cylinder
		return part(p, Vector3.new(len, r * 2, r * 2), CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0), color, material, o)
	end
	--- Brett/Balken von a nach b.
	local function beam(p, a: Vector3, b: Vector3, w: number, h: number, color, material, o)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		return part(p, Vector3.new(w, h, len), CFrame.lookAt(mid, b), color, material, o)
	end
	local function WP(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y + G, z)).Position
	end
	local function sign(p, cf: CFrame, size: Vector3, title: string, sub: string?, bg: Color3, fg: Color3, material)
		local board = part(p, size, cf, bg, material or M.WoodPlanks, { name = "Sign", shadow = true })
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.PixelsPerStud = 40
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.LightInfluence = 0.6
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, if sub then 0.62 else 1)
			l.Font = Enum.Font.FredokaOne
			l.TextScaled = true
			l.TextColor3 = fg
			l.Text = title
			l.Parent = gui
			if sub then
				local s = l:Clone()
				s.Position = UDim2.fromScale(0.08, 0.6)
				s.Size = UDim2.fromScale(0.84, 0.34)
				s.Text = sub
				s.Parent = gui
			end
			gui.Parent = board
		end
		return board
	end
	local function emitter(p: BasePart, props: any): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		for k, v in props do
			e[k] = v
		end
		e.Parent = p
		return e
	end
	local function light(p: BasePart, color: Color3, range: number, brightness: number)
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = brightness
		l.Parent = p
		return l
	end
	local function pick(list, r: number)
		return list[math.clamp(math.floor(r * #list) + 1, 1, #list)]
	end

	---------------------------------------------------------------------------
	-- Pflanzen
	---------------------------------------------------------------------------

	--- Kegel-Etage eines Nadelbaums: Ring aus schrägen Keilen (hoch innen, tief aussen), unten offen.
	--- cf = Mitte der Etage am Stamm, r = Radius aussen, h = Höhe der Schräge.
	local function coneTier(p, cf: CFrame, r: number, h: number, color: Color3, n: number, o)
		local w = 2 * math.pi * r / n * 1.18
		for k = 0, n - 1 do
			local a = k * (2 * math.pi / n)
			part(p, Vector3.new(w, h, r), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -r / 2), color, (o and o.material) or M.Grass, o or { name = "Needles" })
		end
	end

	--- Laubbaum, hochwertig (14.12.2026, Wunsch des Nutzers): verjüngter Stamm aus drei Stücken mit Rinde, Wurzeln,
	--- fünf Äste mit Seitenzweigen, Krone aus vielen Blätter-Büscheln (unten dunkler, oben Licht-Tupfer).
	--- Stamm, Wurzeln und untere Äste sind fest (man läuft nicht durch).
	local function tree(p, d)
		local rng = Random.new(math.floor(d.x * 31 + d.z * 17))
		local s = d.size
		local h = (11 + d.tint * 5) * s
		local bark = C.trunk:Lerp(C.trunkDark, rng:NextNumber(0, 0.6))
		local lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * 0.8 * s
		local foot = WP(d.x, -0.4, d.z)
		local p1 = foot + Vector3.new(0, h * 0.38, 0) + lean * 0.25 + Vector3.new(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)) * s
		local p2 = foot + Vector3.new(0, h * 0.7, 0) + lean * 0.65
		local top = foot + Vector3.new(0, h, 0) + lean
		rod(p, foot, p1, 1.2 * s, bark, M.Wood, { shadow = true, collide = true, name = "Trunk" })
		rod(p, p1, p2, 0.95 * s, bark, M.Wood, { shadow = true, collide = true, name = "Trunk" })
		rod(p, p2, top, 0.68 * s, bark:Lerp(C.trunk, 0.3), M.Wood, { shadow = true, name = "Trunk" })
		-- Rinden-Streifen und Astloch
		for i = 1, 3 do
			local a = d.yaw + i * 2.1
			local off = Vector3.new(math.cos(a), 0, math.sin(a)) * 1.12 * s
			rod(p, foot + off + Vector3.new(0, 0.6 * s, 0), p1 + off * 0.85, 0.16 * s, C.trunkDark, M.Wood, { name = "Bark" })
		end
		ball(p, 0.8 * s, CFrame.new(foot:Lerp(p1, 0.7) + Vector3.new(math.cos(d.yaw), 0, math.sin(d.yaw)) * 1.02 * s), rgb(46, 30, 20), M.SmoothPlastic, { name = "Knot" })
		-- Wurzeln (zwei Stücke, gebogen)
		for i = 1, 5 do
			local a = d.yaw + i * 1.26 + rng:NextNumber(-0.2, 0.2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local r0 = foot + Vector3.new(0, 1.6 * s, 0) + dir * 0.9 * s
			local r1 = foot + dir * 2.4 * s + Vector3.new(0, 0.35 * s, 0)
			local r2 = foot + dir * 4 * s - Vector3.new(0, 0.3, 0)
			rod(p, r0, r1, 0.6 * s, bark, M.Wood, { collide = true, name = "Root" })
			rod(p, r1, r2, 0.38 * s, bark:Lerp(C.trunkDark, 0.4), M.Wood, { name = "Root" })
		end
		-- Äste mit Seitenzweigen, Blätter-Büschel an jedem Ende
		local tips = {}
		for i = 1, 5 do
			local a = d.yaw + i * 1.26 + rng:NextNumber(-0.25, 0.25)
			local from = p1:Lerp(top, 0.35 + i * 0.12)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local to = from + out * (4 + rng:NextNumber(0, 1.6)) * s + Vector3.new(0, (2.4 + rng:NextNumber(0, 1.4)) * s, 0)
			rod(p, from, to, (0.5 - i * 0.04) * s, bark, M.Wood, { name = "Branch" })
			table.insert(tips, to)
			local side = Vector3.new(-out.Z, 0, out.X) * (if i % 2 == 0 then 1 else -1)
			local twig = from:Lerp(to, 0.55)
			local twigEnd = twig + side * 2.2 * s + Vector3.new(0, 1.6 * s, 0)
			rod(p, twig, twigEnd, 0.24 * s, bark, M.Wood, { name = "Twig" })
			table.insert(tips, twigEnd)
		end
		table.insert(tips, top + Vector3.new(0, 1.2 * s, 0))
		-- Krone
		local leafBase = pick(C.leaf, d.tint)
		local shadow = leafBase:Lerp(rgb(30, 70, 30), 0.35)
		local lit = leafBase:Lerp(rgb(196, 236, 120), 0.35)
		ball(p, 10 * s, CFrame.new(top + Vector3.new(0, 1.8 * s, 0)), leafBase, M.Grass, { shadow = true, name = "Leaves" })
		ball(p, 8.5 * s, CFrame.new(top + Vector3.new(0, -0.6 * s, 0)), shadow, M.Grass, { name = "LeavesUnder" })
		for i, t in tips do
			local dsz = (if i == #tips then 7.5 else rng:NextNumber(4.2, 6.2)) * s
			local tint = leafBase:Lerp(pick(C.leaf, rng:NextNumber()), 0.45)
			ball(p, dsz, CFrame.new(t + Vector3.new(0, 0.6 * s, 0)), tint, M.Grass, { shadow = i % 2 == 1, name = "Leaves" })
			ball(p, dsz * 0.62, CFrame.new(t + Vector3.new(rng:NextNumber(-0.8, 0.8) * s, -dsz * 0.32, rng:NextNumber(-0.8, 0.8) * s)), shadow, M.Grass, { name = "LeavesUnder" })
			ball(p, dsz * 0.42, CFrame.new(t + Vector3.new(rng:NextNumber(-1, 1) * s, dsz * 0.42, rng:NextNumber(-1, 1) * s)), lit, M.Grass, { name = "LeavesLight" })
		end
		-- Früchte/Blüten bei manchen Bäumen
		if d.tint > 0.7 then
			for i = 1, 8 do
				local t = tips[(i % #tips) + 1]
				local a = i * 1.7
				ball(p, 0.85 * s, CFrame.new(t + Vector3.new(math.cos(a) * 2.2 * s, -0.4 * s, math.sin(a) * 2.2 * s)), if d.tint > 0.85 then rgb(230, 60, 60) else rgb(255, 220, 240), M.SmoothPlastic, { name = "Fruit" })
			end
		end
	end

	--- Nadelbaum, hochwertig: verjüngter Stamm, 7 hängende Etagen (aussen dunkel, innen heller, Spitzen-Zacken).
	local function pine(p, d)
		local s = d.size
		local rng = Random.new(math.floor(d.x * 19 + d.z * 23))
		local h = 8 * s
		local foot = W(d.x, 0, d.z)
		cyl(p, 1.1 * s, h * 0.6, foot * CFrame.new(0, h * 0.3 - 0.3, 0), C.trunkDark, M.Wood, { shadow = true, collide = true, name = "Trunk" })
		cyl(p, 0.75 * s, h * 0.6, foot * CFrame.new(0, h * 0.85 - 0.3, 0), C.trunkDark:Lerp(C.trunk, 0.3), M.Wood, { shadow = true, collide = true, name = "Trunk" })
		local col = pick(C.pine, d.tint)
		local tiers = 7
		for i = 0, tiers - 1 do
			local t = i / (tiers - 1)
			local r = (6.8 - t * 5.4) * s
			local y = h * 0.42 + i * 2.55 * s
			local rot = foot * CFrame.new(0, y, 0) * CFrame.Angles(0, d.yaw + i * 0.45, 0)
			local n = math.max(7, math.floor(r * 1.6))
			coneTier(p, rot, r, 3.6 * s, col:Lerp(rgb(24, 64, 40), 0.15 + rng:NextNumber(0, 0.15)), n, { class = "WedgePart", name = "Needles", shadow = true })
			-- innere, hellere Schicht (Licht von oben)
			coneTier(p, rot * CFrame.new(0, 0.5 * s, 0) * CFrame.Angles(0, math.pi / n, 0), r * 0.72, 2.8 * s, col:Lerp(C.pine[3], 0.3 + t * 0.3), n, { class = "WedgePart", name = "Needles" })
			if i == 0 then
				cyl(p, r * 0.35, 2 * s, rot, col, M.Grass, { collide = true, name = "NeedleCore" })
			end
		end
		part(p, Vector3.new(0.7, 3.2, 0.7) * s, foot * CFrame.new(0, h * 0.42 + (tiers - 1) * 2.55 * s + 2.6 * s, 0) * CFrame.Angles(0, math.rad(45), 0), col:Lerp(C.pine[3], 0.4), M.Grass, { name = "Top" })
	end

	local function rock(p, d)
		local s = d.size
		local rng = Random.new(math.floor(d.x * 13 + d.z * 7))
		local col = C.rock:Lerp(C.rockDark, d.tint)
		part(p, Vector3.new(3.2, 2.4, 2.8) * s, W(d.x, 0.6 * s, d.z) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), d.yaw, rng:NextNumber(-0.3, 0.3)), col, M.Rock, { shadow = true, collide = true, name = "Rock" })
		part(p, Vector3.new(2, 1.6, 1.8) * s, W(d.x + 1.6 * s, 0.3 * s, d.z - 0.8 * s) * CFrame.Angles(0.4, d.yaw + 1, 0.2), col:Lerp(C.rockDark, 0.4), M.Rock, { name = "Rock" })
		part(p, Vector3.new(1.2, 0.8, 1.1) * s, W(d.x - 1.5 * s, 0.1, d.z + 1.2 * s) * CFrame.Angles(0.2, d.yaw + 2, 0.5), col:Lerp(C.rock, 0.3), M.Rock, { name = "Rock" })
		part(p, Vector3.new(2.2, 0.3, 1.8) * s, W(d.x, 1.75 * s, d.z) * CFrame.Angles(0.1, d.yaw, 0.08), C.moss, M.Grass, { name = "Moss" })
	end

	--- Busch, hochwertig (14.12.2026): dichte Kuppel aus vielen Blätter-Büscheln (unten dunkel, oben Licht-Tupfer),
	--- abstehende Blatt-Spitzen für eine unruhige Silhouette, Beeren oder Blüten. Der Kern ist fest.
	local function bush(p, d)
		local s = d.size
		local rng = Random.new(math.floor(d.x * 11 + d.z * 29))
		local col = pick(C.leaf, d.tint)
		local dark = col:Lerp(rgb(30, 70, 30), 0.4)
		local lit = col:Lerp(rgb(196, 236, 120), 0.35)
		ball(p, 4.4 * s, W(d.x, 1.2 * s, d.z), dark, M.Grass, { shadow = true, collide = true, name = "BushCore" })
		for i = 1, 7 do
			local a = d.yaw + i * 0.9 + rng:NextNumber(-0.2, 0.2)
			local rr = rng:NextNumber(1.2, 2.2) * s
			local dsz = rng:NextNumber(2.4, 3.4) * s
			ball(p, dsz, W(d.x + math.cos(a) * rr, 1 + rng:NextNumber(0, 0.9) * s, d.z + math.sin(a) * rr), col:Lerp(pick(C.leaf, rng:NextNumber()), 0.4), M.Grass, { shadow = i % 3 == 0, name = "Bush" })
		end
		for i = 1, 4 do
			local a = d.yaw + i * 1.57 + 0.4
			ball(p, rng:NextNumber(1.4, 2) * s, W(d.x + math.cos(a) * 0.9 * s, 2.5 * s, d.z + math.sin(a) * 0.9 * s), lit, M.Grass, { name = "BushLight" })
		end
		for i = 1, 8 do
			local a = d.yaw + i * 0.785
			part(p, Vector3.new(0.9 * s, 0.2, 1.8 * s), W(d.x + math.cos(a) * 2.3 * s, 1.4 * s + (i % 2) * 0.6 * s, d.z + math.sin(a) * 2.3 * s) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(math.rad(-30), 0, 0), col, M.Grass, { name = "LeafTip" })
		end
		if d.tint > 0.55 then
			local berry = if d.tint > 0.8 then rgb(210, 40, 60) else pick(C.flowers, (d.tint * 7) % 1)
			for i = 1, 9 do
				local a = d.yaw + i * 0.7
				local rr = (1.6 + (i % 3) * 0.4) * s
				ball(p, 0.5 * s, W(d.x + math.cos(a) * rr, 1.6 * s + (i % 3) * 0.5 * s, d.z + math.sin(a) * rr), berry, M.SmoothPlastic, { name = "Berry" })
			end
		end
	end

	local function flowers(p, d)
		local s = d.size
		local col = pick(C.flowers, d.tint)
		for i = 1, 7 do
			local a = d.yaw + i * 0.9
			local r = (0.6 + (i % 3) * 0.7) * s
			local fx, fz = d.x + math.cos(a) * r, d.z + math.sin(a) * r
			local h = (1 + (i % 2) * 0.5) * s
			part(p, Vector3.new(0.12, h, 0.12), W(fx, h / 2, fz), C.reed, M.SmoothPlastic, { name = "Stem" })
			ball(p, 0.55 * s, W(fx, h + 0.1, fz), if i % 3 == 0 then col:Lerp(rgb(255, 255, 255), 0.4) else col, M.SmoothPlastic, { name = "Blossom" })
			ball(p, 0.22 * s, W(fx, h + 0.32, fz), rgb(255, 220, 70), M.Neon, { name = "Heart" })
		end
	end

	local function tuft(p, d)
		local s = d.size
		local col = C.leaf[3]:Lerp(rgb(150, 196, 80), d.tint)
		for i = 1, 4 do
			local a = d.yaw + i * 1.57
			part(p, Vector3.new(0.18, 2 * s, 0.7 * s), W(d.x, 0.8 * s, d.z) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, math.rad(14 + i * 5)) * CFrame.new(0.3, 0, 0), col, M.Grass, { name = "Grass" })
		end
	end

	local decorBuild = { tree = tree, pine = pine, rock = rock, bush = bush, flowers = flowers, tuft = tuft }
	local lakeDecor -- unten (braucht die Wasser-Helfer)

	---------------------------------------------------------------------------
	-- Gehege
	---------------------------------------------------------------------------

	local GATE = 7 -- halbe Tor-Öffnung

	--- Ruft fn(a, b, inward) für jede Gehege-Seite auf (vorne zwei Stücke wegen Tor).
	local function sides(x0: number, x1: number, z0: number, z1: number, fn)
		fn(Vector2.new(x0, z0), Vector2.new(x1, z0), Vector2.new(0, 1))
		fn(Vector2.new(x0, z0), Vector2.new(x0, z1), Vector2.new(1, 0))
		fn(Vector2.new(x1, z0), Vector2.new(x1, z1), Vector2.new(-1, 0))
		fn(Vector2.new(x0, z1), Vector2.new(-GATE, z1), Vector2.new(0, -1))
		fn(Vector2.new(GATE, z1), Vector2.new(x1, z1), Vector2.new(0, -1))
	end
	local function points(a: Vector2, b: Vector2, spacing: number): { Vector2 }
		local n = math.max(1, math.floor((b - a).Magnitude / spacing + 0.5))
		local out = {}
		for i = 0, n do
			table.insert(out, a:Lerp(b, i / n))
		end
		return out
	end

	local function fenceStakes(p, x0, x1, z0, z1)
		sides(x0, x1, z0, z1, function(a, b)
			local list = points(a, b, 6)
			local prev: Vector3? = nil
			for i, q in list do
				local rng = Random.new(math.floor(q.X * 7 + q.Y * 3))
				local tilt = CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08))
				local h = 4.2 + rng:NextNumber(-0.4, 0.4)
				cyl(p, 0.42, h, W(q.X, h / 2 - 0.4, q.Y) * tilt, C.wood:Lerp(C.woodDark, rng:NextNumber()), M.Wood, { name = "Stake", shadow = true })
				part(p, Vector3.new(0.5, 0.6, 0.5), W(q.X, h - 0.2, q.Y) * tilt * CFrame.Angles(0, math.rad(45), math.rad(45)), C.woodLight, M.Wood, { name = "Tip" })
				local top = WP(q.X, 3.2, q.Y)
				if prev then
					-- Seil mit Durchhang (zwei Stücke)
					local sag = (prev + top) / 2 - Vector3.new(0, 0.7, 0)
					rod(p, prev, sag, 0.09, C.rope, M.Fabric, { name = "Rope" })
					rod(p, sag, top, 0.09, C.rope, M.Fabric, { name = "Rope" })
					if i % 2 == 0 then
						-- kleines Fähnchen am Seil
						part(p, Vector3.new(0.05, 0.6, 0.6), CFrame.new(sag - Vector3.new(0, 0.35, 0)) * (base - base.Position), if i % 4 == 0 then C.flag else C.warnYellow, M.Fabric, { name = "Pennant" })
					end
				end
				prev = top
			end
		end)
		-- Eingangspfosten mit Holzschild
		for _, sx in { -1, 1 } do
			cyl(p, 0.6, 7, W(sx * GATE, 3.1, z1), C.woodDark, M.Wood, { name = "GatePost", shadow = true })
		end
		sign(p, W(0, 5.6, z1) , Vector3.new(GATE * 2 + 1, 2.2, 0.4), "DINO-WIESE", nil, C.woodLight, rgb(70, 44, 24))
	end

	local function fenceWood(p, x0, x1, z0, z1)
		sides(x0, x1, z0, z1, function(a, b, inward)
			local list = points(a, b, 8)
			for i, q in list do
				part(p, Vector3.new(1.1, 6.4, 1.1), W(q.X, 2.8, q.Y), C.wood, M.WoodPlanks, { name = "Post", shadow = true })
				part(p, Vector3.new(1.3, 0.5, 1.3), W(q.X, 6.15, q.Y), C.woodDark, M.Wood, { name = "Cap" })
				part(p, Vector3.new(0.9, 0.9, 0.9), W(q.X, 6.7, q.Y) * CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(math.rad(35), 0, math.rad(35)), C.woodDark, M.Wood, { name = "Tip" })
				if i < #list then
					local n = list[i + 1]
					for _, y in { 2, 4.6 } do
						beam(p, WP(q.X, y, q.Y), WP(n.X, y, n.Y), 0.35, 0.9, C.woodLight:Lerp(C.wood, (i % 3) / 3), M.WoodPlanks, { name = "Rail", shadow = true })
					end
					-- Querstrebe (X-Muster jedes zweite Feld)
					if i % 2 == 1 then
						beam(p, WP(q.X, 1.6, q.Y), WP(n.X, 5, n.Y), 0.3, 0.6, C.wood, M.WoodPlanks, { name = "Brace" })
					end
				end
			end
		end)
		-- Tor: zwei hohe Pfosten mit Bogen und Schild, Laternen
		for _, sx in { -1, 1 } do
			part(p, Vector3.new(1.8, 11, 1.8), W(sx * GATE, 5.2, z1), C.woodDark, M.WoodPlanks, { name = "GatePost", shadow = true })
			part(p, Vector3.new(2.3, 0.7, 2.3), W(sx * GATE, 10.9, z1), C.wood, M.Wood, { name = "Cap" })
			local lamp = part(p, Vector3.new(0.9, 1.2, 0.9), W(sx * (GATE + 1.4), 8, z1 + 0.6), rgb(255, 214, 140), M.Neon, { name = "Lantern", transparency = 0.1 })
			part(p, Vector3.new(1.2, 0.3, 1.2), W(sx * (GATE + 1.4), 8.75, z1 + 0.6), C.steelDark, M.Metal)
			beam(p, WP(sx * GATE, 9, z1), WP(sx * (GATE + 1.4), 9, z1 + 0.6), 0.2, 0.2, C.steelDark, M.Metal)
			light(lamp, rgb(255, 200, 120), 16, 0.6)
		end
		beam(p, WP(-GATE - 1, 10.2, z1), WP(GATE + 1, 10.2, z1), 0.9, 1, C.woodDark, M.WoodPlanks, { name = "Arch", shadow = true })
		sign(p, W(0, 8.4, z1 + 0.3), Vector3.new(GATE * 2 - 1.5, 2.6, 0.4), "DINO-PARK", nil, C.woodLight, rgb(70, 44, 24))
	end

	local function fenceStone(p, x0, x1, z0, z1)
		local h = 7
		sides(x0, x1, z0, z1, function(a, b, inward)
			local list = points(a, b, 16)
			for i, q in list do
				-- Pfeiler
				part(p, Vector3.new(3.4, h + 2, 3.4), W(q.X, (h + 2) / 2 - 0.5, q.Y), C.stoneDark, M.Cobblestone, { name = "Pillar", shadow = true, collide = true })
				part(p, Vector3.new(4, 0.8, 4), W(q.X, h + 1.7, q.Y), C.slate, M.Slate, { name = "PillarCap" })
				part(p, Vector3.new(2.2, 0.7, 2.2), W(q.X, h + 2.4, q.Y), C.slate, M.Slate, { name = "PillarCap" })
				if i < #list then
					local n = list[i + 1]
					local from, to = WP(q.X, h / 2 - 0.5, q.Y), WP(n.X, h / 2 - 0.5, n.Y)
					beam(p, from, to, 2.4, h, C.stone, M.Cobblestone, { name = "Wall", shadow = true, collide = true })
					beam(p, from + Vector3.new(0, h / 2 + 0.3, 0), to + Vector3.new(0, h / 2 + 0.3, 0), 3, 0.6, C.slate, M.Slate, { name = "WallCap" })
					-- Moos und Efeu an der Innenseite
					local m = (q + n) / 2 + inward * 1.3
					part(p, Vector3.new(4 + (i % 3), 2.2, 0.3), W(m.X, 1.2 + (i % 2), m.Y) * CFrame.lookAt(Vector3.zero, Vector3.new(inward.X, 0, inward.Y)), C.moss, M.Grass, { name = "Moss" })
					for k = 1, 3 do
						local t = (k - 0.5) / 3
						local v = q:Lerp(n, t) + inward * 1.25
						part(p, Vector3.new(0.6, 3 + k % 2, 0.25), W(v.X, h - 1.8, v.Y) * CFrame.lookAt(Vector3.zero, Vector3.new(inward.X, 0, inward.Y)), C.leaf[4], M.Grass, { name = "Ivy" })
					end
				end
			end
		end)
		-- Tor: Torbogen aus Stein mit zwei Fackeln
		for _, sx in { -1, 1 } do
			part(p, Vector3.new(4.5, 14, 4.5), W(sx * (GATE + 1.6), 6.5, z1), C.stoneDark, M.Cobblestone, { name = "GateTower", shadow = true, collide = true })
			part(p, Vector3.new(5.4, 1, 5.4), W(sx * (GATE + 1.6), 13.9, z1), C.slate, M.Slate)
			for cx = -1, 1, 2 do
				part(p, Vector3.new(1.3, 1.4, 1.3), W(sx * (GATE + 1.6) + cx * 1.9, 15, z1 + 1.9), C.slate, M.Slate)
				part(p, Vector3.new(1.3, 1.4, 1.3), W(sx * (GATE + 1.6) + cx * 1.9, 15, z1 - 1.9), C.slate, M.Slate)
			end
			-- Fackel
			local holder = W(sx * (GATE + 1.6) - sx * 0.3, 8.5, z1 + 2.6)
			part(p, Vector3.new(0.4, 2, 0.4), holder, C.woodDark, M.Wood)
			local flame = part(p, Vector3.new(0.7, 0.9, 0.7), holder * CFrame.new(0, 1.3, 0), rgb(255, 150, 50), M.Neon, { name = "Flame", transparency = 0.2 })
			local fire = Instance.new("Fire")
			fire.Size = 2.2
			fire.Heat = 6
			fire.Color = rgb(255, 140, 40)
			fire.SecondaryColor = rgb(255, 220, 90)
			fire.Parent = flame
			light(flame, rgb(255, 160, 70), 18, 0.9)
		end
		beam(p, WP(-GATE - 3.8, 12, z1), WP(GATE + 3.8, 12, z1), 4.2, 3, C.stoneDark, M.Cobblestone, { name = "GateArch", shadow = true })
		part(p, Vector3.new(2.4, 2.4, 0.5), W(0, 12, z1 + 2.2) * CFrame.Angles(0, 0, math.rad(45)), C.slate, M.Slate, { name = "Keystone" })
		sign(p, W(0, 12, z1 + 2.15), Vector3.new(GATE * 2 - 2, 2, 0.3), "DINO-PARK", nil, C.slate, rgb(255, 230, 160), M.Slate)
	end

	local function fenceElectric(p, x0, x1, z0, z1)
		local h = 15
		sides(x0, x1, z0, z1, function(a, b, inward)
			local list = points(a, b, 10)
			local inV = Vector3.new(inward.X, 0, inward.Y)
			for i, q in list do
				part(p, Vector3.new(2.4, 1.6, 2.4), W(q.X, 0.4, q.Y), C.stoneDark, M.Concrete, { name = "Foot" })
				part(p, Vector3.new(0.9, h, 0.9), W(q.X, h / 2, q.Y), C.steel, M.Metal, { name = "Post", shadow = true, collide = true })
				part(p, Vector3.new(1.3, 0.5, 1.3), W(q.X, h + 0.2, q.Y), C.steelDark, M.Metal, { name = "Cap" })
				-- Ausleger nach innen
				local arm0 = WP(q.X, h - 0.5, q.Y)
				beam(p, arm0, arm0 + (base - base.Position) * inV * 2 + Vector3.new(0, 1.2, 0), 0.35, 0.35, C.steelDark, M.Metal, { name = "Arm" })
				for _, wy in { 3.5, 7.5, 11.5 } do
					part(p, Vector3.new(0.5, 0.5, 0.5), W(q.X + inward.X * 0.55, wy, q.Y + inward.Y * 0.55), rgb(240, 240, 230), M.SmoothPlastic, { name = "Insulator" })
				end
				if i < #list then
					local n = list[i + 1]
					local m = (q + n) / 2
					local len = (n - q).Magnitude
					beam(p, WP(q.X, h / 2, q.Y), WP(n.X, h / 2, n.Y), 0.2, h - 2, rgb(160, 170, 175), M.DiamondPlate, { name = "Mesh", transparency = 0.72, collide = true })
					for _, ry in { 1.2, h - 1 } do
						beam(p, WP(q.X, ry, q.Y), WP(n.X, ry, n.Y), 0.45, 0.45, C.steelDark, M.Metal, { name = "Rail" })
					end
					for _, wy in { 3.5, 7.5, 11.5 } do
						local wire = beam(p, WP(q.X + inward.X * 0.55, wy, q.Y + inward.Y * 0.55), WP(n.X + inward.X * 0.55, wy, n.Y + inward.Y * 0.55), 0.14, 0.14, C.wire, M.Neon, { name = "Wire" })
						table.insert(anim.wires, { part = wire, dim = 0 })
					end
					local topWire = beam(p, WP(q.X + inward.X * 2, h + 0.7, q.Y + inward.Y * 2), WP(n.X + inward.X * 2, h + 0.7, n.Y + inward.Y * 2), 0.16, 0.16, C.wire, M.Neon, { name = "Wire" })
					table.insert(anim.wires, { part = topWire, dim = 0 })
					if i % 3 == 1 then
						local sc = W(m.X + inward.X * -0.3, 5, m.Y + inward.Y * -0.3) * CFrame.lookAt(Vector3.zero, Vector3.new(-inward.X, 0, -inward.Y))
						sign(p, sc, Vector3.new(4.4, 3, 0.2), "GEFAHR", "Hochspannung", C.warnYellow, C.warnBlack, M.SmoothPlastic)
					end
				end
			end
		end)
		-- Grosses Tor mit Warnstreifen, Drehleuchten und Schild
		for _, sx in { -1, 1 } do
			local px = sx * (GATE + 2)
			part(p, Vector3.new(4, 22, 4), W(px, 10.5, z1), rgb(200, 196, 186), M.Concrete, { name = "Pillar", shadow = true, collide = true })
			for k = 0, 5 do
				part(p, Vector3.new(4.2, 1, 4.2), W(px, 1 + k * 1, z1), if k % 2 == 0 then C.warnYellow else C.warnBlack, M.SmoothPlastic, { name = "Stripe" })
			end
			part(p, Vector3.new(2.6, 1, 2.6), W(px, 22, z1), C.steelDark, M.Metal)
			local dome = part(p, Vector3.new(2, 2, 2), W(px, 23.3, z1), rgb(255, 150, 40), M.Neon, { name = "Beacon", transparency = 0.15, class = "Part" })
			local spot = Instance.new("SpotLight")
			spot.Color = rgb(255, 150, 40)
			spot.Range = 40
			spot.Angle = 50
			spot.Brightness = 1.2
			spot.Face = Enum.NormalId.Front
			spot.Parent = dome
			table.insert(anim.beacons, { part = dome, phase = if sx < 0 then 0 else math.pi })
		end
		beam(p, WP(-GATE - 4.5, 19.5, z1), WP(GATE + 4.5, 19.5, z1), 3.4, 3, C.steel, M.DiamondPlate, { name = "GateBeam", shadow = true })
		local s = sign(p, W(0, 16, z1), Vector3.new(GATE * 2 - 0.5, 4.4, 0.6), "DINO-PARK", "Betreten auf eigene Gefahr", rgb(32, 55, 52), C.warnYellow, M.Metal)
		local glow = part(p, Vector3.new(GATE * 2, 0.25, 0.3), W(0, 18.35, z1 + 0.3), C.wire, M.Neon, { name = "Wire" })
		table.insert(anim.wires, { part = glow, dim = 0 })
	end

	--- Stufe 5 "Titanen-Festung" (14.12.2026, Wunsch des Nutzers: "richtig krasses Gehege am Schluss"):
	--- Basaltmauer mit Zinnen, Lava-Rinne innen, Banner aussen, Strom-Leitung über den Zinnen, sieben runde Wachtürme
	--- mit drehenden Suchscheinwerfern, Torhaus mit Fallgitter, Feuerbecken und einem Dino-Schädel über dem Tor.
	local function fenceFortress(p, x0, x1, z0, z1)
		local h = 14
		local basalt = rgb(56, 54, 62)
		local basaltLight = rgb(86, 84, 94)
		local lava = rgb(255, 112, 30)
		local bone = rgb(236, 226, 200)
		local banner = rgb(150, 30, 34)
		local gold = rgb(255, 196, 60)
		local rot = base - base.Position
		local function tower(x: number, z: number, r: number, th: number, phase: number)
			cyl(p, r + 1, 2, W(x, 0.6, z), basalt, M.Basalt, { name = "TowerFoot", shadow = true, collide = true })
			cyl(p, r, th, W(x, th / 2, z), basaltLight, M.Basalt, { name = "Tower", shadow = true, collide = true })
			cyl(p, r + 0.15, 0.7, W(x, th * 0.3, z), lava, M.Neon, { name = "LavaBand" })
			cyl(p, r + 0.15, 0.4, W(x, th * 0.62, z), gold, M.Metal, { name = "GoldBand" })
			cyl(p, r + 1.3, 1.3, W(x, th + 0.5, z), basalt, M.Basalt, { name = "TowerRing", shadow = true })
			for k = 0, 9 do
				local a = k * math.pi / 5
				part(p, Vector3.new(1.7, 2, 1.7), W(x + math.cos(a) * (r + 0.7), th + 2.1, z + math.sin(a) * (r + 0.7)) * CFrame.Angles(0, -a, 0), basalt, M.Basalt, { name = "Merlon" })
			end
			for k = 0, 3 do
				cyl(p, (r + 0.6) * (1 - k * 0.24), 1.7, W(x, th + 3.6 + k * 1.6, z), rgb(126, 34, 30):Lerp(rgb(66, 18, 16), k / 3), M.Slate, { name = "Roof", shadow = true })
			end
			part(p, Vector3.new(0.4, 3.2, 0.4), W(x, th + 11, z), C.steelDark, M.Metal, { name = "FlagPole" })
			part(p, Vector3.new(0.12, 1.6, 2.6), W(x, th + 11.8, z + 1.3), banner, M.Fabric, { name = "Flag" })
			local dome = part(p, Vector3.new(2.2, 2.2, 2.2), W(x, th + 8.6, z), rgb(255, 228, 170), M.Neon, { name = "Searchlight", transparency = 0.1 })
			local spot = Instance.new("SpotLight")
			spot.Color = rgb(255, 230, 180)
			spot.Range = 70
			spot.Angle = 28
			spot.Brightness = 2.2
			spot.Face = Enum.NormalId.Front
			spot.Parent = dome
			table.insert(anim.beacons, { part = dome, phase = phase })
			-- Fenster-Schlitze mit Glut
			for k = 0, 3 do
				local a = k * math.pi / 2 + 0.4
				part(p, Vector3.new(0.5, 2.2, 0.9), W(x + math.cos(a) * (r - 0.1), th * 0.75, z + math.sin(a) * (r - 0.1)) * CFrame.Angles(0, -a, 0), lava, M.Neon, { name = "Slit" })
			end
		end
		local function brazier(x: number, z: number)
			cyl(p, 1.6, 3, W(x, 1.5, z), basalt, M.Basalt, { name = "Brazier", collide = true, shadow = true })
			cyl(p, 2, 0.6, W(x, 3.2, z), gold, M.Metal, { name = "BrazierRim" })
			local coal = cyl(p, 1.6, 0.4, W(x, 3.3, z), lava, M.Neon, { name = "Coals" })
			local fire = Instance.new("Fire")
			fire.Size = 5
			fire.Heat = 12
			fire.Color = rgb(255, 120, 30)
			fire.SecondaryColor = rgb(255, 220, 80)
			fire.Parent = coal
			light(coal, rgb(255, 150, 60), 26, 1.4)
		end

		-- Mauern
		sides(x0, x1, z0, z1, function(a, b, inward)
			local list = points(a, b, 12)
			local inV = rot * Vector3.new(inward.X, 0, inward.Y)
			for i = 1, #list - 1 do
				local q, n = list[i], list[i + 1]
				local from, to = WP(q.X, h / 2 - 0.5, q.Y), WP(n.X, h / 2 - 0.5, n.Y)
				beam(p, from, to, 4, h, basaltLight:Lerp(basalt, (i % 3) / 4), M.Basalt, { name = "Wall", shadow = true, collide = true })
				beam(p, WP(q.X, 0.6, q.Y), WP(n.X, 0.6, n.Y), 5.6, 2.2, basalt, M.Basalt, { name = "WallFoot", collide = true })
				beam(p, from + Vector3.new(0, h / 2 + 0.35, 0), to + Vector3.new(0, h / 2 + 0.35, 0), 4.8, 0.7, basalt, M.Slate, { name = "WallCap" })
				-- Zinnen
				local seg = n - q
				local len = seg.Magnitude
				local dir = seg.Unit
				local cnt = math.max(2, math.floor(len / 3))
				for k = 0, cnt - 1, 2 do
					local m = q + dir * ((k + 0.5) * len / cnt)
					local pos = WP(m.X, h + 1.7, m.Y)
					part(p, Vector3.new(4.2, 2.2, len / cnt), CFrame.lookAt(pos, pos + rot * Vector3.new(dir.X, 0, dir.Y)), basalt, M.Basalt, { name = "Merlon", shadow = true })
				end
				-- Strom-Leitung über den Zinnen
				local wire = beam(p, WP(q.X, h + 3.3, q.Y) + inV * 1.2, WP(n.X, h + 3.3, n.Y) + inV * 1.2, 0.16, 0.16, C.wire, M.Neon, { name = "Wire" })
				table.insert(anim.wires, { part = wire, dim = 0 })
				-- Lava-Rinne innen am Fuss
				local lv = beam(p, WP(q.X, 0.1, q.Y) + inV * 3.4, WP(n.X, 0.1, n.Y) + inV * 3.4, 1.3, 0.3, lava, M.Neon, { name = "Lava" })
				beam(p, WP(q.X, 0.05, q.Y) + inV * 3.4, WP(n.X, 0.05, n.Y) + inV * 3.4, 2.4, 0.25, basalt, M.Basalt, { name = "LavaEdge" })
				if i % 3 == 0 then
					light(lv, lava, 16, 0.9)
				end
				-- Banner aussen
				if i % 2 == 1 then
					local m = (q + n) / 2
					local bpos = WP(m.X, h - 4.5, m.Y) - inV * 2.15
					local bcf = CFrame.lookAt(bpos, bpos - inV)
					part(p, Vector3.new(3.2, 7, 0.15), bcf, banner, M.Fabric, { name = "Banner" })
					part(p, Vector3.new(3.4, 0.3, 0.2), bcf * CFrame.new(0, 3.6, 0), gold, M.Metal, { name = "BannerRod" })
					part(p, Vector3.new(1.4, 1.4, 0.18), bcf * CFrame.new(0, 0.6, -0.05) * CFrame.Angles(0, 0, math.rad(45)), gold, M.Metal, { name = "BannerEmblem" })
				end
			end
		end)

		-- Wachtürme: vier Ecken, hinten Mitte, Seiten Mitte
		local th = h + 9
		tower(x0, z0, 5, th, 0)
		tower(x1, z0, 5, th, 1.6)
		tower(x0, z1, 5, th, 3.1)
		tower(x1, z1, 5, th, 4.7)
		tower((x0 + x1) / 2, z0, 5.5, th + 4, 2.2)
		tower(x0, (z0 + z1) / 2, 5, th, 5.5)
		tower(x1, (z0 + z1) / 2, 5, th, 0.8)

		-- Torhaus
		local gx = GATE + 5.5
		for _, sx in { -1, 1 } do
			tower(sx * gx, z1, 5.5, 28, if sx < 0 then 1.1 else 4.2)
			brazier(sx * (GATE + 2.2), z1 + 7)
		end
		beam(p, WP(-gx, 22, z1), WP(gx, 22, z1), 6, 6, basaltLight, M.Basalt, { name = "GateArch", shadow = true })
		beam(p, WP(-gx, 25.4, z1), WP(gx, 25.4, z1), 6.8, 0.8, basalt, M.Slate, { name = "GateCap" })
		for k = -4, 4 do
			part(p, Vector3.new(1.6, 2, 2), W(k * 2.7, 26.8, z1), basalt, M.Basalt, { name = "Merlon" })
		end
		-- Fallgitter (hochgezogen)
		for k = -3, 3 do
			part(p, Vector3.new(0.45, 5.5, 0.45), W(k * 2, 16.6, z1 + 2.2), C.steelDark, M.Metal, { name = "Portcullis" })
			part(p, Vector3.new(0.5, 0.9, 0.5), W(k * 2, 13.7, z1 + 2.2) * CFrame.Angles(0, math.rad(45), 0), C.steelDark, M.Metal, { name = "PortcullisTip" })
		end
		for _, y in { 15, 17.4, 19.2 } do
			part(p, Vector3.new(GATE * 2 + 1, 0.35, 0.35), W(0, y, z1 + 2.2), C.steelDark, M.Metal, { name = "Portcullis" })
		end
		sign(p, W(0, 22, z1 + 3.05), Vector3.new(GATE * 2 + 6, 3.6, 0.4), "TITANEN-FESTUNG", "Dino-Park", rgb(36, 28, 30), gold, M.Slate)
		-- Dino-Schädel über dem Tor
		local sk = W(0, 30.5, z1 + 1.8)
		ball(p, 6.2, sk, bone, M.SmoothPlastic, { name = "Skull", shadow = true })
		part(p, Vector3.new(4.2, 3.2, 5.2), sk * CFrame.new(0, -0.8, 3.4), bone, M.SmoothPlastic, { name = "Snout", shadow = true })
		part(p, Vector3.new(3.8, 1, 4.4), sk * CFrame.new(0, -2.9, 3.2), bone:Lerp(rgb(200, 186, 150), 0.4), M.SmoothPlastic, { name = "Jaw" })
		for _, sx in { -1, 1 } do
			ball(p, 1.8, sk * CFrame.new(sx * 1.6, 0.9, 2.3), rgb(30, 22, 20), M.SmoothPlastic, { name = "EyeSocket" })
			ball(p, 0.7, sk * CFrame.new(sx * 1.6, 0.9, 2.95), lava, M.Neon, { name = "Eye" })
			rod(p, (sk * CFrame.new(sx * 2.4, 2.4, 0.4)).Position, (sk * CFrame.new(sx * 4.6, 5.2, -0.6)).Position, 0.5, bone, M.SmoothPlastic, { name = "Horn" })
			for k = 0, 3 do
				part(p, Vector3.new(0.45, 1.1, 0.45), sk * CFrame.new(sx * (0.6 + k * 0.45), -2.1, 5.4 - k * 0.6), rgb(250, 246, 236), M.SmoothPlastic, { name = "Tooth" })
			end
		end
		local eyeGlow = part(p, Vector3.new(0.5, 0.5, 0.5), sk * CFrame.new(0, 0.9, 3.4), lava, M.Neon, { name = "EyeGlow", transparency = 1 })
		light(eyeGlow, lava, 14, 1.5)
	end

	local fenceBuild = { fenceStakes, fenceWood, fenceStone, fenceElectric, fenceFortress }

	---------------------------------------------------------------------------
	-- Wasserbecken
	---------------------------------------------------------------------------

	local function reeds(p, cx, cz, r, count, seed)
		local rng = Random.new(seed)
		for i = 1, count do
			local a = rng:NextNumber(0, math.pi * 2)
			local rr = r + rng:NextNumber(-1.5, 1.2)
			local x, z = cx + math.cos(a) * rr, cz + math.sin(a) * rr
			for k = 1, 3 do
				local ox, oz = rng:NextNumber(-0.7, 0.7), rng:NextNumber(-0.7, 0.7)
				local h = rng:NextNumber(3.5, 6)
				local tilt = CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.12, 0.12))
				part(p, Vector3.new(0.14, h, 0.14), W(x + ox, h / 2 - 2.2, z + oz) * tilt, C.reed, M.Grass, { name = "Reed" })
				if k == 1 then
					part(p, Vector3.new(0.4, 1.2, 0.4), W(x + ox, h - 2.6, z + oz) * tilt, C.cattail, M.Fabric, { name = "Cattail" })
				else
					part(p, Vector3.new(0.08, h * 0.8, 0.5), W(x + ox, h * 0.4 - 2.2, z + oz) * tilt * CFrame.Angles(0, a, math.rad(12)), C.reed:Lerp(C.leaf[3], 0.4), M.Grass, { name = "Blade" })
				end
			end
		end
	end
	local function lilies(p, cx, cz, r, count, seed)
		local rng = Random.new(seed)
		for i = 1, count do
			local a = rng:NextNumber(0, math.pi * 2)
			local rr = r * rng:NextNumber(0.3, 0.85)
			local x, z = cx + math.cos(a) * rr, cz + math.sin(a) * rr
			local d = rng:NextNumber(1.8, 3)
			cyl(p, d / 2, 0.12, W(x, WL + 0.05, z), C.lily, M.SmoothPlastic, { name = "LilyPad" })
			if i % 2 == 0 then
				for k = 1, 5 do
					local pa = k * 1.26
					part(p, Vector3.new(0.3, 0.5, 0.7), W(x + math.cos(pa) * 0.3, WL + 0.4, z + math.sin(pa) * 0.3) * CFrame.Angles(0, -pa, 0) * CFrame.Angles(math.rad(30), 0, 0), C.lotus, M.SmoothPlastic, { name = "Petal" })
				end
				ball(p, 0.4, W(x, WL + 0.45, z), rgb(255, 220, 80), M.Neon, { name = "LotusHeart" })
			end
		end
	end
	local function shoreStones(p, cx, cz, r, count, seed)
		local rng = Random.new(seed)
		for i = 1, count do
			local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local rr = r + rng:NextNumber(0.5, 2.5)
			local s = rng:NextNumber(0.8, 1.8)
			part(p, Vector3.new(1.6, 1, 1.3) * s, W(cx + math.cos(a) * rr, -0.1, cz + math.sin(a) * rr) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), a, rng:NextNumber(-0.4, 0.4)), C.rock:Lerp(C.rockDark, rng:NextNumber()), M.Slate, { name = "ShoreStone" })
		end
	end
	local function ripples(p, cx, cz, r, count)
		for i = 1, count do
			local a = i * 2.4
			local rr = r * (0.2 + 0.6 * (i / count))
			local rp = part(p, Vector3.new(1 + i % 4, 0.05, 0.25), W(cx + math.sin(a) * rr, WL + 0.03, cz + math.cos(a) * rr) * CFrame.Angles(0, a, 0), rgb(220, 250, 255), M.SmoothPlastic, { name = "Ripple", transparency = 0.4 })
			table.insert(anim.foam, { part = rp, base = rp.CFrame, phase = a })
		end
	end

	local function waterStage(p, stage: number, wz)
		local cx, cz, r = wz.x, wz.z, wz.r
		ripples(p, cx, cz, r, 6 + stage * 3)
		shoreStones(p, cx, cz, r + 3, 8 + stage * 4, 31 + stage)
		lilies(p, cx, cz, r, 3 + stage * 3, 41 + stage)
		local inward = Vector2.new(1, 0.35).Unit -- vom See zur Park-Mitte
		if stage >= 2 then
			reeds(p, cx, cz, r, 8 + stage * 4, 51 + stage)
			local a = math.atan2(inward.Y, inward.X) + 1.1
			local lx, lz = cx + math.cos(a) * (r + 2.5), cz + math.sin(a) * (r + 2.5)
			rod(p, WP(lx - 3, 0.4, lz - 1), WP(lx + 3, 0.6, lz + 1.5), 0.9, C.trunk, M.Wood, { name = "Log", shadow = true })
		end
		if stage >= 3 then
			-- Steg vom Ufer (Park-Seite) auf den See
			local wc = Vector2.new(cx, cz)
			local start = wc + inward * (r + 4)
			local stop = wc + inward * (r * 0.35)
			local side = Vector2.new(-inward.Y, inward.X)
			local n = 12
			for i = 0, n do
				local q = start:Lerp(stop, i / n)
				beam(p, WP(q.X - side.X * 2, 0.3, q.Y - side.Y * 2), WP(q.X + side.X * 2, 0.3, q.Y + side.Y * 2), 1.15, 0.3, C.woodLight:Lerp(C.wood, (i % 3) / 3), M.WoodPlanks, { name = "Plank", shadow = true, collide = true })
				if i % 3 == 0 then
					for _, sd in { -1, 1 } do
						local pp = q + side * sd * 2.1
						cyl(p, 0.35, 6.5, W(pp.X, -2.3, pp.Y), C.woodDark, M.Wood, { name = "DockPost" })
					end
				end
			end
			for _, sd in { -1, 1 } do
				local o = side * sd * 2.2
				beam(p, WP(start.X + o.X, 1.6, start.Y + o.Y), WP(stop.X + o.X, 1.6, stop.Y + o.Y), 0.25, 0.25, C.rope, M.Fabric, { name = "Rail" })
			end
			local lamp = part(p, Vector3.new(0.8, 1.1, 0.8), W(stop.X, 3.4, stop.Y), rgb(255, 214, 140), M.Neon, { name = "DockLamp", transparency = 0.1 })
			cyl(p, 0.18, 3, W(stop.X, 1.6, stop.Y), C.steelDark, M.Metal)
			light(lamp, rgb(255, 200, 120), 18, 0.7)
			-- Ruderboot
			local bc = W(cx - side.X * r * 0.4, WL + 0.3, cz - side.Y * r * 0.4) * CFrame.Angles(0, 0.6, 0)
			part(p, Vector3.new(3.2, 0.4, 7), bc, C.wood, M.WoodPlanks, { name = "Boat" })
			for _, sd in { -1, 1 } do
				part(p, Vector3.new(0.3, 1.2, 7), bc * CFrame.new(sd * 1.6, 0.6, 0), C.woodLight, M.WoodPlanks, { name = "Boat" })
			end
			part(p, Vector3.new(3.2, 1.2, 0.3), bc * CFrame.new(0, 0.6, -3.4), C.woodLight, M.WoodPlanks, { name = "Boat" })
			part(p, Vector3.new(3.2, 0.25, 0.9), bc * CFrame.new(0, 0.7, 0.6), C.woodDark, M.WoodPlanks, { name = "Seat" })
			part(p, Vector3.new(0.2, 0.15, 6), bc * CFrame.new(1.2, 1.1, 0.3) * CFrame.Angles(0, 0.4, 0.2), C.woodDark, M.Wood, { name = "Oar" })
		end
		local cl = wz.cliff
		if stage >= 4 and cl then
			-- Wasserfall: vom Fels in der Ecke (Terrain vom Server) in den See
			local d = wz.dir
			local d3 = (base - base.Position) * Vector3.new(d.X, 0, d.Y)
			local side = Vector2.new(-d.Y, d.X)
			local topY = 27.5
			local edge = cl + d * (T.cliffRadius * 0.88)
			local function at(off: number, fwd: number, y: number): CFrame
				local q = edge + side * off + d * fwd
				local pos = WP(q.X, y, q.Y)
				return CFrame.lookAt(pos, pos + d3)
			end
			for i = -1, 1 do
				local w = if i == 0 then 6 else 2.2
				local h = topY - WL + 1
				local sheet = part(p, Vector3.new(w, h, 0.6), at(i * 3.6, 1.2 + math.abs(i) * 0.3, (topY + WL) / 2), C.waterfall, M.Glass, { name = "Waterfall", transparency = if i == 0 then 0.25 else 0.45, reflectance = 0.05 })
				sheet.CastShadow = false
			end
			part(p, Vector3.new(7, 0.8, 3), at(0, -0.5, topY), C.waterfall, M.Glass, { name = "Lip", transparency = 0.3 })
			for i = 1, 14 do
				local off = ((i % 7) - 3) * 0.9
				local y0 = topY - (i * 2.1) % (topY - WL)
				local cf0 = at(off, 1.8, 0)
				local streak = part(p, Vector3.new(0.35, 4.5, 0.2), cf0 + Vector3.new(0, y0, 0), C.foam, M.Neon, { name = "Streak", transparency = 0.45 })
				streak.CastShadow = false
				table.insert(anim.streaks, { part = streak, cf = cf0, top = topY, y = y0, speed = 26 + (i % 4) * 4 })
			end
			local foot = at(0, 3.5, WL + 0.1)
			for k = 1, 3 do
				local f = cyl(p, 2 + k * 1.6, 0.15, foot * CFrame.new(0, 0.05 * k, -k * 0.8), C.foam, M.SmoothPlastic, { name = "Foam", transparency = 0.25 + k * 0.15 })
				table.insert(anim.foam, { part = f, base = f.CFrame, phase = k, pulse = true })
			end
			local mist = part(p, Vector3.new(7, 1, 3), foot * CFrame.new(0, 1, -1), C.foam, M.SmoothPlastic, { name = "MistSource", transparency = 1 })
			emitter(mist, {
				Texture = SMOKE, Rate = 18, Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(2, 5),
				SpreadAngle = Vector2.new(60, 60), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(rgb(240, 250, 255)), LightEmission = 0.3, Acceleration = Vector3.new(0, 1.5, 0),
			})
			emitter(mist, {
				Texture = SPARKLE, Rate = 10, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(4, 9),
				SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(0.6, 0), Color = ColorSequence.new(rgb(220, 245, 255)), LightEmission = 0.8,
				Acceleration = Vector3.new(0, -12, 0),
			})
			-- Büsche und Farne auf und am Fels
			for k = 1, 9 do
				local a = k * 0.7
				local rr = T.cliffRadius * (0.55 + (k % 3) * 0.2)
				ball(p, 2.2 + (k % 3), W(cl.X + math.cos(a) * rr * 0.6 - d.X * 2, 4 + (k % 4) * 6, cl.Y + math.sin(a) * rr * 0.6 - d.Y * 2), C.leaf[(k % 5) + 1], M.Grass, { name = "CliffBush" })
			end
		end
	end

	---------------------------------------------------------------------------
	-- Eiszeit-Ecke
	---------------------------------------------------------------------------

	local function crystal(p, x, y, z, h, yaw, tilt)
		local cf = W(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
		local c = part(p, Vector3.new(h * 0.3, h, h * 0.3), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0), C.crystal, M.Glass, { name = "Crystal", transparency = 0.25, reflectance = 0.15 })
		part(p, Vector3.new(h * 0.21, h * 0.21, h * 0.21), cf * CFrame.new(0, h, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), C.crystal:Lerp(rgb(255, 255, 255), 0.4), M.Glass, { name = "CrystalTip", transparency = 0.2 })
		return c
	end
	local function icicle(p, x, y, z, len)
		for k = 0, 2 do
			local w = 0.9 * (1 - k / 3)
			part(p, Vector3.new(w, len / 3, w), W(x, y - (k + 0.5) * len / 3, z), C.ice:Lerp(rgb(255, 255, 255), k * 0.2), M.Glass, { name = "Icicle", transparency = 0.2 })
		end
	end
	local function snowman(p, x, z, yaw)
		local cf = W(x, 0, z) * CFrame.Angles(0, yaw, 0)
		ball(p, 4.4, cf * CFrame.new(0, 1.8, 0), C.snow, M.Snow, { name = "Snowman", shadow = true })
		ball(p, 3.2, cf * CFrame.new(0, 4.8, 0), C.snow, M.Snow, { name = "Snowman", shadow = true })
		ball(p, 2.3, cf * CFrame.new(0, 7, 0), C.snow, M.Snow, { name = "Snowman", shadow = true })
		for _, sx in { -0.4, 0.4 } do
			ball(p, 0.3, cf * CFrame.new(sx, 7.3, -1.05), rgb(25, 25, 25), M.SmoothPlastic)
		end
		part(p, Vector3.new(0.3, 0.3, 1.2), cf * CFrame.new(0, 7, -1.5), rgb(255, 140, 40), M.SmoothPlastic, { name = "Carrot" })
		for i = 1, 3 do
			ball(p, 0.3, cf * CFrame.new(0, 4.2 + i * 0.6, -1.5 + math.abs(i - 2) * 0.1), rgb(25, 25, 25), M.SmoothPlastic)
		end
		for _, sx in { -1, 1 } do
			rod(p, (cf * CFrame.new(sx * 1.4, 5, 0)).Position, (cf * CFrame.new(sx * 3.4, 6.2, 0)).Position, 0.12, C.trunkDark, M.Wood)
		end
		cyl(p, 1.1, 0.2, cf * CFrame.new(0, 8.05, 0), rgb(40, 40, 50), M.Fabric)
		cyl(p, 0.75, 1.1, cf * CFrame.new(0, 8.6, 0), rgb(40, 40, 50), M.Fabric)
		part(p, Vector3.new(2.6, 0.4, 0.5), cf * CFrame.new(0, 6.1, -0.9), rgb(220, 50, 60), M.Fabric, { name = "Scarf" })
	end

	local function snowPine(p, x: number, z: number, s: number, yaw: number)
		local h = 6 * s
		local foot = W(x, 0, z)
		cyl(p, 0.9 * s, h, foot * CFrame.new(0, h / 2 - 0.3, 0), C.trunkDark, M.Wood, { shadow = true, collide = true, name = "Trunk" })
		for i = 0, 4 do
			local r = (6 - i * 1.12) * s
			local y = h * 0.55 + i * 3 * s
			local n = math.max(7, math.floor(r * 1.6))
			local cf = foot * CFrame.new(0, y, 0) * CFrame.Angles(0, yaw + i * 0.4, 0)
			coneTier(p, cf, r, 3.6 * s, C.pine[2]:Lerp(C.pine[1], i * 0.15), n, { class = "WedgePart", name = "Needles", shadow = true })
			-- Schnee auf der Schräge (etwas kleiner, leicht darüber)
			coneTier(p, cf * CFrame.new(0, 0.55 * s, 0) * CFrame.Angles(0, math.pi / n, 0), r * 0.78, 2.6 * s, C.snow, n, { class = "WedgePart", name = "Snow", material = M.Snow })
		end
		cyl(p, 0.6 * s, 2.4 * s, foot * CFrame.new(0, h * 0.55, 0), C.trunkDark, M.Wood, { collide = true, name = "Trunk" })
		part(p, Vector3.new(0.8, 2.6, 0.8) * s, foot * CFrame.new(0, h * 0.55 + 4 * 3 * s + 2.8 * s, 0) * CFrame.Angles(0, math.rad(45), 0), C.snow, M.Snow, { name = "Top" })
	end
	local function snowBush(p, x: number, z: number, s: number)
		for i = 1, 3 do
			local a = i * 2.1
			local rr = if i == 1 then 0 else 1.3 * s
			local d = (3.4 - i * 0.3) * s
			ball(p, d, W(x + math.cos(a) * rr, 1 * s, z + math.sin(a) * rr), C.leaf[4], M.Grass, { name = "Bush", collide = i == 1 })
			ball(p, d * 0.85, W(x + math.cos(a) * rr, 1.55 * s, z + math.sin(a) * rr), C.snow, M.Snow, { name = "BushSnow" })
		end
	end
	local function snowRock(p, x: number, z: number, s: number, yaw: number)
		part(p, Vector3.new(3, 2.2, 2.6) * s, W(x, 0.6 * s, z) * CFrame.Angles(0.2, yaw, 0.15), C.rockDark, M.Rock, { name = "Rock", collide = true })
		part(p, Vector3.new(2.8, 0.6, 2.4) * s, W(x, 1.75 * s, z) * CFrame.Angles(0.2, yaw, 0.15), C.snow, M.Snow, { name = "SnowCap" })
	end

	lakeDecor = function(p, l)
		ripples(p, l.x, l.z, l.r, 6 + math.floor(l.r / 3))
		shoreStones(p, l.x, l.z, l.r + 3, 8 + math.floor(l.r / 2), math.floor(l.x * 7 + l.z))
		lilies(p, l.x, l.z, l.r, 2 + math.floor(l.r / 4), math.floor(l.x + l.z * 3))
		if l.r > 10 then
			reeds(p, l.x, l.z, l.r, 6 + math.floor(l.r / 3), math.floor(l.x * 3 + l.z))
		end
	end

	local function iceStage(p, stage: number, iz)
		local rng = Random.new(900 + stage)
		local w, d = iz.x1 - iz.x0, iz.z1 - iz.z0
		local function free(x: number, z: number, m: number): boolean
			if iz.lakeR > 0 and (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < (iz.lakeR + m) ^ 2 then
				return false
			end
			if stage >= 3 and (x - iz.caveX) ^ 2 + (z - iz.caveZ) ^ 2 < (9 + stage * 4 + m) ^ 2 then
				return false
			end
			return true
		end
		-- Verschneite Tannen entlang der zwei Parkränder und verstreut
		local count = 4 + stage * 4
		for i = 1, count do
			local x, z
			if i % 3 == 0 then
				x, z = iz.x1 - rng:NextNumber(4, 9), iz.z0 + rng:NextNumber(8, d - 6)
			elseif i % 3 == 1 then
				x, z = iz.x0 + rng:NextNumber(6, w - 8), iz.z0 + rng:NextNumber(4, 9)
			else
				x, z = rng:NextNumber(iz.x0 + 6, iz.x1 - 6), rng:NextNumber(iz.z0 + 6, iz.z1 - 6)
			end
			if free(x, z, 6) then
				snowPine(p, x, z, rng:NextNumber(0.8, 1.35), rng:NextNumber(0, 6))
			end
		end
		for i = 1, 5 + stage * 3 do
			local x, z = rng:NextNumber(iz.x0 + 3, iz.x1 - 3), rng:NextNumber(iz.z0 + 3, iz.z1 - 3)
			if free(x, z, 4) then
				if i % 3 == 0 then
					snowRock(p, x, z, rng:NextNumber(0.8, 1.6), rng:NextNumber(0, 6))
				else
					snowBush(p, x, z, rng:NextNumber(0.8, 1.3))
				end
			end
		end
		-- Schild an der Ecke zur Park-Mitte
		local sx, sz = iz.x0 + 3, iz.z1 - 3
		cyl(p, 0.3, 5, W(sx, 2.2, sz), C.woodDark, M.Wood)
		sign(p, W(sx, 4.4, sz) * CFrame.Angles(0, math.rad(-45), 0), Vector3.new(6.4, 1.8, 0.3), "EISZEIT-ECKE", nil, C.woodLight, rgb(40, 90, 140))
		part(p, Vector3.new(6.6, 0.35, 0.6), W(sx, 5.4, sz) * CFrame.Angles(0, math.rad(-45), 0), C.snow, M.Snow, { name = "SnowCap" })
		-- Schneemann
		snowman(p, iz.x0 + w * 0.3, iz.z1 - d * 0.25, 0.8)
		if stage >= 3 then
			snowman(p, iz.x0 + w * 0.62, iz.z1 - 6, -0.4)
		end
		if iz.lakeR > 0 then
			-- Gefrorener See: Risse im Eis, Eisloch, eingefrorene Steine, Kristalle am Ufer
			local lx, lz, lr = iz.lakeX, iz.lakeZ, iz.lakeR
			for i = 1, 9 do
				local a = i * 0.7 + rng:NextNumber(-0.2, 0.2)
				local len = lr * rng:NextNumber(0.4, 0.9)
				local from = WP(lx + math.cos(a) * len * 0.15, 0.04, lz + math.sin(a) * len * 0.15)
				local to = WP(lx + math.cos(a) * len, 0.04, lz + math.sin(a) * len)
				beam(p, from, to, 0.12, 0.05, rgb(235, 250, 255), M.SmoothPlastic, { name = "Crack", transparency = 0.2 })
			end
			cyl(p, 1.6, 0.1, W(lx + lr * 0.35, 0.03, lz - lr * 0.2), rgb(40, 90, 130), M.SmoothPlastic, { name = "IceHole" })
			cyl(p, 1.9, 0.08, W(lx + lr * 0.35, 0.02, lz - lr * 0.2), C.snow, M.Snow, { name = "IceHoleRim" })
			for i = 1, 3 do
				local a = i * 2.2
				part(p, Vector3.new(1.4, 0.6, 1.2), W(lx + math.cos(a) * lr * 0.55, 0.1, lz + math.sin(a) * lr * 0.55) * CFrame.Angles(0.2, a, 0.1), C.rockDark, M.Rock, { name = "FrozenRock" })
			end
			for i = 1, 2 + stage do
				local a = i * 2.5 + 0.4
				local x, z = lx + math.cos(a) * (lr + 3), lz + math.sin(a) * (lr + 3)
				for k = 1, 3 do
					crystal(p, x + rng:NextNumber(-1, 1), 0, z + rng:NextNumber(-1, 1), rng:NextNumber(2, 4) * (0.8 + stage * 0.15), rng:NextNumber(0, 6), rng:NextNumber(-0.35, 0.35))
				end
			end
		end
		if stage >= 3 then
			-- Eishöhle in der Ecke: Eiszapfen an der Öffnung, blaues Licht, Kristalle, Stosszähne
			local hr = 8 + stage * 4 -- wie ParkService/Tycoon (14.12.2026)
			local out = Vector2.new(-1, 1).Unit
			local mouth = Vector2.new(iz.caveX, iz.caveZ) + out * (hr * 0.75)
			local across = Vector2.new(out.Y, -out.X)
			for k = -3, 3 do
				local q = mouth + across * k * 1.2
				icicle(p, q.X, 5.2 - math.abs(k) * 0.35, q.Y, 1.6 + (k % 2) * 1.4)
			end
			local glow = part(p, Vector3.new(1, 1, 1), W(iz.caveX, 2, iz.caveZ), C.crystal, M.Neon, { name = "CaveGlow", transparency = 0.4 })
			light(glow, rgb(120, 200, 255), 22, 2)
			for k = 1, 6 do
				local a = k * 1.05
				crystal(p, iz.caveX + math.cos(a) * hr * 0.35, -0.8, iz.caveZ + math.sin(a) * hr * 0.35, 3 + (k % 3) * 1.5, a, math.rad(15))
			end
			for _, sd in { -1, 1 } do
				local q = mouth + across * sd * 3.8 + out * 1.5
				local root = WP(q.X, 0, q.Y)
				local mid = root + Vector3.new(out.X * 2.2 + across.X * sd * 0.8, 4.5, out.Y * 2.2 + across.Y * sd * 0.8)
				local tip = mid + Vector3.new(-across.X * sd * 1.6, 2.2, -across.Y * sd * 1.6)
				rod(p, root, mid, 0.55, rgb(240, 230, 205), M.SmoothPlastic, { name = "Tusk" })
				rod(p, mid, tip, 0.4, rgb(245, 238, 215), M.SmoothPlastic, { name = "Tusk" })
			end
			-- Schneefall über der Ecke
			local snow = part(p, Vector3.new(w, 1, d), W((iz.x0 + iz.x1) / 2, 40, (iz.z0 + iz.z1) / 2), C.snow, M.SmoothPlastic, { name = "SnowSource", transparency = 1 })
			emitter(snow, {
				Texture = SPARKLE, Rate = 18 + stage * 6, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(4, 7),
				EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(15, 15),
				Size = NumberSequence.new(0.5), Color = ColorSequence.new(rgb(255, 255, 255)), LightEmission = 0.4,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.8) }),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
			})
		end
		if stage >= 4 then
			-- Gletscher: Eisspitzen vor den Eiswänden
			for i = 1, 10 do
				local alongRight = i % 2 == 0
				local t = rng:NextNumber(0.3, 0.95)
				local x = if alongRight then iz.x1 - rng:NextNumber(8, 13) else iz.x1 - d * t
				local z = if alongRight then iz.z0 + d * t else iz.z0 + rng:NextNumber(8, 13)
				if free(x, z, 3) then
					local h = rng:NextNumber(6, 12)
					part(p, Vector3.new(2.6, h, 2.6), W(x, h / 2 - 1, z) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), i, rng:NextNumber(-0.2, 0.2)), C.ice:Lerp(C.iceDeep, rng:NextNumber()), M.Glacier, { name = "IceSpike", shadow = true })
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- Grenzen: Grundstück und nächste Erweiterung
	---------------------------------------------------------------------------

	local function bounds(p, state)
		local half = ParkConfig.size / 2 - 2
		-- Grundstücksgrenze: kleine Steine
		for _, q in points(Vector2.new(-half, -half), Vector2.new(half, -half), 24) do
			part(p, Vector3.new(1.6, 1.4, 1.6), W(q.X, 0.4, q.Y) * CFrame.Angles(0, q.X, 0), C.stoneDark, M.Slate, { name = "BoundaryStone" })
		end
		for _, sx in { -half, half } do
			for _, q in points(Vector2.new(sx, -half), Vector2.new(sx, half), 24) do
				part(p, Vector3.new(1.6, 1.4, 1.6), W(q.X, 0.4, q.Y) * CFrame.Angles(0, q.Y, 0), C.stoneDark, M.Slate, { name = "BoundaryStone" })
			end
		end
		-- Rand der gekauften Fläche: weisse Randsteine (aussen ist alles grün, so sieht man die Grenze)
		do
			local x0, x1, z0, z1 = T.rect(state.area)
			for _, edge in {
				{ Vector2.new(x0, z0), Vector2.new(x1, z0) },
				{ Vector2.new(x0, z0), Vector2.new(x0, z1) },
				{ Vector2.new(x1, z0), Vector2.new(x1, z1) },
			} do
				local list = points(edge[1], edge[2], 4)
				for i = 1, #list - 1 do
					local a, b = list[i], list[i + 1]
					beam(p, WP(a.X, 0.15, a.Y), WP(b.X, 0.15, b.Y), 1.1, 0.5, if i % 2 == 0 then rgb(236, 232, 220) else rgb(222, 218, 206), M.Limestone, { name = "Edging" })
				end
			end
		end
		-- Nächste Erweiterung: Pflöcke mit orangen Bändern
		if state.area < #T.area then
			local x0, x1, z0, z1 = T.rect(state.area + 1)
			local function stake(q: Vector2, corner: boolean)
				local h = if corner then 3.4 else 2.4
				part(p, Vector3.new(0.35, h, 0.35), W(q.X, h / 2 - 0.3, q.Y), C.woodLight, M.Wood, { name = "SurveyStake" })
				part(p, Vector3.new(0.4, 0.5, 0.4), W(q.X, h - 0.6, q.Y), C.flag, M.Neon, { name = "SurveyTip", transparency = 0.15 })
			end
			for _, edge in {
				{ Vector2.new(x0, z0), Vector2.new(x1, z0) },
				{ Vector2.new(x0, z0), Vector2.new(x0, z1) },
				{ Vector2.new(x1, z0), Vector2.new(x1, z1) },
			} do
				local list = points(edge[1], edge[2], 10)
				for i, q in list do
					stake(q, i == 1 or i == #list)
				end
			end
			if isMine then
				sign(p, W(x0 + 2, 3, z0 + 2) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(6, 2, 0.25), "Erweiterung", T.area[state.area + 1].name, C.flag, rgb(255, 255, 255), M.SmoothPlastic)
			end
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------

	local function plotModel(): Instance?
		local root = Workspace:FindFirstChild(ParkConfig.world.folderName)
		return root and root:FindFirstChild("Plot_" .. tostring(plotIndex))
	end

	local function rise(g: Folder, center: Vector3?)
		local parts = {}
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
		local info = TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		for i, bp in parts do
			local goal = bp.CFrame
			local delay = if center then math.min(1.2, (bp.Position - center).Magnitude / 120) else 0
			bp.CFrame = goal - Vector3.new(0, 7, 0)
			task.delay(delay, function()
				if bp.Parent then
					TweenService:Create(bp, info, { CFrame = goal }):Play()
				end
			end)
		end
		if center then
			local puff = part(folder, Vector3.new(1, 1, 1), CFrame.new(center), C.foam, M.SmoothPlastic, { transparency = 1 })
			local e = emitter(puff, {
				Texture = SPARKLE, Rate = 0, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(10, 26),
				SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(1.2, 0), LightEmission = 1,
				Color = ColorSequence.new(rgb(255, 240, 150), rgb(150, 255, 160)), Acceleration = Vector3.new(0, -14, 0),
			})
			e:Emit(70)
			task.delay(3, function()
				puff:Destroy()
			end)
		end
	end

	local function rebuild(name: string, k: string, animateIn: boolean, center: Vector3?, fn: (Folder) -> ())
		if keys[name] == k then
			return
		end
		keys[name] = k
		local token = (tokens[name] or 0) + 1
		tokens[name] = token
		task.spawn(function()
			local g = Instance.new("Folder")
			g.Name = name
			local ok, err = pcall(fn, g)
			if not ok then
				warn(`[ParkController] Ausbau {name} Park {plotIndex}: {err}`)
			end
			if tokens[name] ~= token or not alive then
				g:Destroy()
				return
			end
			local old = groups[name]
			if old then
				old:Destroy()
				-- Animations-Einträge zu gelöschten Teilen wegräumen
				for _, list in anim do
					for i = #list, 1, -1 do
						local e = list[i]
						local bp = e.part or (e.model and e.model[1])
						if typeof(bp) == "Instance" and not bp:IsDescendantOf(g) and bp.Parent == nil then
							table.remove(list, i)
						elseif typeof(bp) ~= "Instance" and e.boat and not animateIn then
							-- Boot: CFrame-Eintrag, wird beim Wasser-Neubau ersetzt
						end
					end
				end
			end
			groups[name] = g
			if animateIn then
				rise(g, center)
			end
			g.Parent = folder
		end)
	end

	local first = true
	local lastArea: number? = nil
	local function update()
		local model = plotModel()
		local state = T.fromAttributes(model)
		if model == nil or model:GetAttribute("Tycoon_area") == nil then
			return -- Server hat den Stand noch nicht gesetzt
		end
		local animateIn = not first
		first = false
		local x0, x1, z0, z1 = T.rect(state.area)
		local areaCenter = WP(0, 1, (z0 + z1) / 2)
		local wz, iz = T.waterZone(state), T.iceZone(state)
		local areaChanged = lastArea ~= nil and lastArea ~= state.area
		lastArea = state.area
		rebuild("Decor", `{state.area}/{state.water}/{state.ice}`, animateIn and areaChanged, areaCenter, function(g)
			for _, d in T.getDecor() do
				if d.level <= state.area and not T.inWaterBox(wz, d.x, d.z, 3) then
					if T.inIce(iz, d.x, d.z, 2) then
						local iz2 = iz :: any
						local nearLake = iz2.lakeR > 0 and (d.x - iz2.lakeX) ^ 2 + (d.z - iz2.lakeZ) ^ 2 < (iz2.lakeR + 5) ^ 2
						local nearCave = state.ice >= 3 and (d.x - iz2.caveX) ^ 2 + (d.z - iz2.caveZ) ^ 2 < (12 + state.ice * 4) ^ 2
						if not nearLake and not nearCave then
							if d.kind == "tree" or d.kind == "pine" then
								snowPine(g, d.x, d.z, d.size, d.yaw)
							elseif d.kind == "bush" then
								snowBush(g, d.x, d.z, d.size)
							elseif d.kind == "rock" then
								snowRock(g, d.x, d.z, d.size, d.yaw)
							end
						end
					else
						decorBuild[d.kind](g, d)
					end
				end
			end
			for _, l in T.getLakes() do
				if T.lakeVisible(state, l) then
					lakeDecor(g, l)
				end
			end
		end)
		rebuild("Fence", `{state.area}/{state.fence}`, animateIn, WP(0, 1, z1), function(g)
			if state.fence > 0 then
				fenceBuild[state.fence](g, x0 + 1, x1 - 1, z0 + 1, z1)
			end
		end)
		rebuild("Water", `{state.area}/{state.water}`, animateIn, if wz then WP(wz.x, 1, wz.z) else nil, function(g)
			if wz then
				waterStage(g, state.water, wz)
			end
		end)
		rebuild("Ice", `{state.area}/{state.ice}`, animateIn, if iz then WP((iz.x0 + iz.x1) / 2, 1, (iz.z0 + iz.z1) / 2) else nil, function(g)
			if iz then
				iceStage(g, state.ice, iz)
			end
		end)
		rebuild("Bounds", tostring(state.area), false, nil, function(g)
			bounds(g, state)
		end)
	end

	local conns: { RBXScriptConnection } = {}
	local watched: Instance? = nil
	local pollTimer = 0
	local function watch()
		local model = plotModel()
		if model == watched then
			return
		end
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		watched = model
		if model then
			for _, a in { "Tycoon_area", "Tycoon_fence", "Tycoon_water", "Tycoon_ice" } do
				table.insert(conns, model:GetAttributeChangedSignal(a):Connect(function()
					task.defer(update)
				end))
			end
		end
		update()
	end
	watch()

	function self.step(dt: number, near: boolean)
		if not alive then
			return
		end
		pollTimer -= dt
		if pollTimer <= 0 then
			pollTimer = 1
			watch()
		end
		if not near then
			return
		end
		clock += dt
		for _, w in anim.wires do
			if w.part.Parent then
				if w.dim > 0 then
					if clock >= w.dim then
						w.dim = 0
						w.part.Transparency = 0
					end
				elseif math.random() < dt * 0.5 then
					w.dim = clock + 0.04 + math.random() * 0.1
					w.part.Transparency = 0.5
				end
			end
		end
		for _, b in anim.beacons do
			if b.part.Parent then
				local pos = b.part.Position
				b.part.CFrame = CFrame.new(pos) * CFrame.Angles(0, clock * 4 + b.phase, 0)
			end
		end
		for _, f in anim.floes do
			local bob = CFrame.new(0, math.sin(clock * 1.4 + f.phase) * 0.18, 0) * CFrame.Angles(math.sin(clock * 0.9 + f.phase) * 0.03, math.sin(clock * 0.2 + f.phase) * 0.05, math.cos(clock * 1.1 + f.phase) * 0.03)
			if f.part and f.part.Parent then
				f.part.CFrame = f.base * bob * CFrame.Angles(0, 0, math.rad(90))
				local top = f.model[2]
				if top and top.Parent then
					top.CFrame = f.base * bob * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90))
				end
			end
		end
		for _, a in anim.aurora do
			if a.part.Parent then
				a.part.CFrame = a.base * CFrame.new(0, math.sin(clock * 0.6 + a.phase) * 1.5, math.sin(clock * 0.4 + a.phase) * 2)
				a.part.Transparency = 0.62 + 0.18 * math.sin(clock * 0.8 + a.phase * 1.3)
			end
		end
		for _, s in anim.streaks do
			if s.part.Parent then
				s.y -= s.speed * dt
				if s.y < WL then
					s.y += s.top - WL
				end
				s.part.CFrame = s.cf + Vector3.new(0, s.y, 0)
			end
		end
		for _, f in anim.foam do
			if f.part.Parent then
				if f.pulse then
					local k = 1 + 0.06 * math.sin(clock * 5 + f.phase)
					f.part.CFrame = f.base * CFrame.new(0, 0.05 * math.sin(clock * 3 + f.phase), 0)
					f.part.Transparency = 0.3 + 0.2 * (0.5 + 0.5 * math.sin(clock * 4 + f.phase))
					local _ = k
				else
					f.part.CFrame = f.base * CFrame.new(math.sin(clock * 0.7 + f.phase) * 0.4, 0, 0)
				end
			end
		end
	end

	function self.destroy()
		alive = false
		for _, c in conns do
			c:Disconnect()
		end
		folder:Destroy()
	end

	return self
end

return Tycoon
