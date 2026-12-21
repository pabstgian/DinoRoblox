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
local ParkKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ParkKit"))
local ParkPixel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ParkPixel"))
local SnowPark = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("SnowPark")) -- Weihnachts-Event
local ParkThemes = require(ConfigFolder:WaitForChild("ParkThemes"))

local Tycoon = {}

--- Deko-Ordner je Park (Grasbüschel und Büsche "P<i>" wie T.getDecor), damit Wander angefressene Büschel
--- schrumpfen lassen kann (20.12.2026, Wunsch des Nutzers: Dinos bücken sich und fressen).
Tycoon.decorFolders = {} :: { [number]: Folder }

--- Neueste Baum-Modelle (20.12.2026, Wunsch des Nutzers): ServerStorage.MapModels.Trees, vom Server nach
--- ReplicatedStorage.ParkModels kopiert (ParkService/Tycoon). Fehlt der Ordner, bauen die alten Funktionen.
local function parkModel(name: string): Model?
	local root = ReplicatedStorage:FindFirstChild("ParkModels")
	local m = root and root:FindFirstChild(name, true)
	return if m and m:IsA("Model") then m else nil
end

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

--- 21.12.2026: Drachen-Park und Unterwasser-Park (Untermodule Themen/dragon, Themen/ocean) ändern nur Farben und tauschen
--- einzelne Bau-Funktionen aus. Der Dino-Park läuft ohne Thema.
local DINO = C
--- Lädt das Thema einer Parzelle (nil beim Dino-Park).
function Tycoon.themeModule(plotIndex: number): any
	local id = ParkThemes.of(plotIndex)
	if id == "dino" then
		return nil
	end
	local ok, mod = pcall(function()
		return require((script.Parent :: Instance):WaitForChild("Themen", 10):WaitForChild(id, 10) :: ModuleScript)
	end)
	if not ok then
		warn(`[ParkController] Park-Thema {id}: {mod}`)
		return nil
	end
	return mod
end

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

--- Kleinteile, die der Handy-Modus weglässt (20.12.2026): am kleinen Bildschirm kaum zu sehen, aber viele Teile.
local LITE_SKIP: { [string]: boolean } = {
	Bark = true, Knot = true, Twig = true, LeafTip = true, Berry = true, Fruit = true, Ivy = true, Insulator = true,
	Arm = true, Cap = true, Tip = true, Pennant = true, Blade = true, LavaEdge = true, BannerRod = true,
	BannerEmblem = true, Tooth = true, PortcullisTip = true, Slit = true, GoldBand = true,
}
--- Feste Teile (21.12.2026, Wunsch des Nutzers: nicht mehr durch die Objekte im Park laufen). Zusätzlich zu `collide`.
local SOLID: { [string]: boolean } = {
	Rock = true, ArchRock = true, FrozenRock = true, ShoreStone = true, BoundaryStone = true, Gem = true, Crystal = true,
	IceSpike = true, Tusk = true, Snowman = true, Stake = true, Driftwood = true, DockPost = true, Rail = true,
	Bench = true, BenchBack = true, SignPost = true, Log = true,
}
--- Platzhalter für weggelassene Teile (hängt nirgends, Aufrufer dürfen Eigenschaften setzen).
local SKIPPED = Instance.new("Part")

--- light (Handy, 19.12.2026): keine Blumen und Grasbüschel, nur jeder zweite Busch; einfachere Bäume.
--- 20.12.2026 (Wunsch des Nutzers: Ausbauten ruckeln am Handy): Alle Bau-Aufträge laufen nacheinander mit festem
--- Zeitbudget je Bild, Pflanzen und Seen werden einzeln geführt (ein Kauf baut nur, was sich wirklich ändert).
function Tycoon.new(plotIndex: number, parent: Instance, isMine: boolean, light: boolean?)
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local self = {}
	local themeModule = Tycoon.themeModule(plotIndex)
	local C = if themeModule then setmetatable(themeModule.colors, { __index = DINO }) :: any else DINO
	local theme: any = nil -- Bau-Funktionen des Themas (unten gefüllt)
	local lite = light == true -- `light` heisst weiter unten die Lampen-Funktion
	local alive = true
	local folder = Instance.new("Folder")
	folder.Name = "Tycoon"
	folder.Parent = parent

	local groups: { [string]: Folder } = {}
	local keys: { [string]: string } = {}
	local tokens: { [string]: number } = {}
	local anim = { beacons = {}, wires = {}, floes = {}, aurora = {}, streaks = {}, foam = {}, lamps = {}, movers = {} }
	local clock = 0
	local stepAcc = 0
	local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}
	local dimmed: { any } = {} -- Drähte, die gerade flackern
	local built = 0
	-- Zeitbudget je Bild: beim ersten Aufbau mehr, bei einem Kauf wenig (sonst ruckelt es)
	local budget = if lite then 0.006 else 0.012
	local slice = os.clock()
	local function breathe()
		if os.clock() - slice > budget then
			task.wait()
			slice = os.clock()
		end
		if not alive then
			error("Park abgebaut", 0)
		end
	end

	-- Alle Höhen relativ zur sichtbaren Bodenhöhe des Terrains
	local G = T.groundY
	local WL = -G -- Wasseroberfläche relativ zum Boden
	local function W(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y + G, z)
	end

	local function part(p: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, o: any?): BasePart
		o = o or {}
		if lite and o.name and LITE_SKIP[o.name] then
			return SKIPPED
		end
		local inst = Instance.new(o.class or "Part")
		inst.Anchored = true
		inst.CanCollide = o.collide == true or (o.name ~= nil and SOLID[o.name] == true)
		inst.CanQuery = false
		inst.CanTouch = false
		inst.CastShadow = o.shadow == true and not lite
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
		if built % 12 == 0 then
			breathe()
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
	local function light(p: BasePart, color: Color3, range: number, brightness: number): PointLight?
		if lite and brightness < 1 then
			return nil -- Handy: nur die hellen Lampen
		end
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

	--- Bausatz aus Shared/ParkKit (Blender-Entwurf im Stil des Zeitportals), zählt fürs Zeitbudget mit.
	local function kit(p: Instance, name: string, cf: CFrame, o: any?): Model
		local m, n = ParkKit.build(name, cf, p, o)
		built += n
		breathe()
		return m
	end

	--- Pixel-Modell aus Shared/ParkPixel (Blender-Entwurf im Stil der Bäume). shadow = ab welchem Volumen Schatten.
	local function pixel(p: Instance, name: string, cf: CFrame, scale: number, shadow: number?, collide: boolean?)
		local _, n = ParkPixel.place(name, cf, scale, p, { shadow = if lite then nil else shadow, collide = collide })
		built += n
		breathe()
	end

	--- Baum-Modell (Pivot = Fuss). Handy: LOD-Fassung "_Mid" mit 5-7 Teilen.
	--- 21.12.2026 (Wunsch des Nutzers): Stamm und Blätter sind fest, nur die kleinen Zier-Blöcke ("Akzent") nicht.
	local SNOWY = { Baum_Rund = "Baum_Rund_Schnee", Baum_Herbst = "Baum_Rund_Schnee", Baum_Urzeit = "Baum_Urzeit_Schnee", Baum_Hoch = "Baum_Schnee" }
	local function baum(p: Instance, name: string, x: number, z: number, scale: number, yaw: number, snowy: boolean?): boolean
		if snowy then
			name = SNOWY[name] or name
		end
		local src = (lite and parkModel(name .. "_Mid")) or parkModel(name)
		if src == nil then
			return false
		end
		local m = src:Clone()
		for _, bp in m:GetDescendants() do
			if bp:IsA("BasePart") then
				bp.Anchored = true
				bp.CanCollide = bp.Name ~= "Akzent"
				bp.CanQuery = false
				bp.CanTouch = false
				bp.CastShadow = not lite
				built += 1
			end
		end
		m:ScaleTo(scale)
		m:PivotTo(W(x, -0.35, z) * CFrame.Angles(0, yaw, 0))
		local trunk = Instance.new("Part")
		trunk.Name = "TrunkCollider"
		trunk.Shape = Enum.PartType.Cylinder
		trunk.Size = Vector3.new(16 * scale, 3.2 * scale, 3.2 * scale)
		trunk.CFrame = W(x, 8 * scale, z) * CFrame.Angles(0, 0, math.rad(90))
		trunk.Transparency = 1
		trunk.Anchored = true
		trunk.CanQuery = false
		trunk.CanTouch = false
		trunk.Parent = m
		m.Parent = p
		breathe()
		return true
	end
	local TREE_KINDS = { "Baum_Rund", "Baum_Urzeit", "Baum_Rund", "Baum_Herbst", "Baum_Urzeit", "Baum_Rund" }
	local function treeModel(p, d, snowy: boolean?): boolean
		return baum(p, pick(TREE_KINDS, d.tint), d.x, d.z, 0.32 + 0.22 * d.size, d.yaw, snowy)
	end
	local function pineModel(p, d, snowy: boolean?): boolean
		return baum(p, "Baum_Hoch", d.x, d.z, 0.34 + 0.24 * d.size, d.yaw, snowy)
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

	--- Findling (20.12.2026, Wunsch des Nutzers: Steine viel grösser und schöner): drei verkantete Blöcke, Kiesel,
	--- Moos- oder Schneekappe. Farben wie die Felsen der Lobby.
	local ROCK = { rgb(168, 151, 122), rgb(154, 139, 116), rgb(181, 166, 138), rgb(140, 127, 108) }
	local MOSS = { rgb(127, 162, 60), rgb(110, 154, 53), rgb(168, 188, 74) }
	local function boulder(p, x: number, z: number, s: number, yaw: number, tint: number, cap: string?)
		local rng = Random.new(math.floor(x * 13 + z * 7))
		local col = pick(ROCK, tint)
		local cf = W(x, 0, z) * CFrame.Angles(0, yaw, 0)
		part(p, Vector3.new(4.2, 3, 3.6) * s, cf * CFrame.new(0, 1 * s, 0) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25)), col, M.Rock, { shadow = true, collide = true, name = "Rock" })
		part(p, Vector3.new(3, 2.6, 2.8) * s, cf * CFrame.new(1.3 * s, 1.7 * s, -0.5 * s) * CFrame.Angles(0.35, 0.8, 0.2), col:Lerp(ROCK[4], 0.4), M.Rock, { shadow = true, name = "Rock" })
		part(p, Vector3.new(2.4, 1.6, 2.2) * s, cf * CFrame.new(-1.6 * s, 0.5 * s, 1 * s) * CFrame.Angles(0.2, 1.9, 0.4), col:Lerp(ROCK[3], 0.3), M.Rock, { name = "Rock" })
		part(p, Vector3.new(1.2, 0.8, 1) * s, cf * CFrame.new(2.4 * s, 0.2 * s, 1.4 * s) * CFrame.Angles(0.5, 2.6, 0.3), col, M.Rock, { name = "Pebble" })
		if cap == "moss" then
			part(p, Vector3.new(3, 0.45, 2.6) * s, cf * CFrame.new(0.2 * s, 2.55 * s, 0) * CFrame.Angles(0.1, 0.3, 0.06), pick(MOSS, tint), M.Grass, { name = "Moss" })
			part(p, Vector3.new(1.6, 0.35, 1.5) * s, cf * CFrame.new(1.5 * s, 3.05 * s, -0.5 * s) * CFrame.Angles(0.35, 0.8, 0.2), pick(MOSS, 1 - tint), M.Grass, { name = "Moss" })
		elseif cap == "snow" then
			part(p, Vector3.new(3.4, 0.6, 3) * s, cf * CFrame.new(0.1 * s, 2.6 * s, 0) * CFrame.Angles(0.1, 0.3, 0.06), C.snow, M.Snow, { name = "SnowCap" })
			part(p, Vector3.new(2, 0.5, 1.8) * s, cf * CFrame.new(1.5 * s, 3.1 * s, -0.5 * s) * CFrame.Angles(0.35, 0.8, 0.2), C.snow, M.Snow, { name = "SnowCap" })
		end
	end
	local function rock(p, d, snowy: boolean?)
		boulder(p, d.x, d.z, d.size * 0.8, d.yaw, d.tint, if snowy then "snow" elseif d.tint > 0.45 then "moss" else nil)
	end
	--- Kristall-Büschel (leuchtend) für den Steingarten.
	local GEM = { rgb(90, 220, 255), rgb(190, 120, 255), rgb(255, 120, 200), rgb(120, 255, 190) }
	local function gems(p, cf: CFrame, s: number, tint: number)
		local col = pick(GEM, tint)
		for k = 1, 4 do
			local a = k * 1.6 + tint * 3
			local h = (2.2 + (k % 3) * 0.9) * s
			part(p, Vector3.new(0.7 * s, h, 0.7 * s), cf * CFrame.Angles(0, a, 0) * CFrame.new(0.5 * s, 0, 0) * CFrame.Angles(0, 0, math.rad(12 + k * 6)) * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0), if k == 1 then col:Lerp(rgb(255, 255, 255), 0.4) else col, M.SmoothPlastic, { name = if k == 1 then "Gem" else "GemSmall", transparency = 0.1 })
		end
	end
	--- Felsgruppe des Steingartens (Stein-Stufe 1-4): mehrere Findlinge, ab Stufe 2 Moos und Farne, ab Stufe 3
	--- leuchtende Kristalle.
	local function formation(p, d, snowy: boolean?, stage: number?)
		local st = stage or 1
		local rng = Random.new(math.floor(d.x * 5 + d.z * 11))
		local n = 3 + math.floor(d.tint * 3)
		local cap = if snowy then "snow" elseif st >= 2 then "moss" else nil
		boulder(p, d.x, d.z, d.size * 1.25, d.yaw, d.tint, cap)
		for i = 1, n do
			local a = d.yaw + i * (2 * math.pi / n) + rng:NextNumber(-0.3, 0.3)
			local rr = rng:NextNumber(3.5, 5.5) * d.size
			boulder(p, d.x + math.cos(a) * rr, d.z + math.sin(a) * rr, d.size * rng:NextNumber(0.45, 0.8), a, rng:NextNumber(), cap)
		end
		if st >= 2 and not snowy then
			for i = 1, 5 do
				local a = d.yaw + i * 1.3
				local rr = rng:NextNumber(2, 6) * d.size
				local fx, fz = d.x + math.cos(a) * rr, d.z + math.sin(a) * rr
				if not lite then
					pixel(p, if i % 2 == 0 then "Gras_Dunkel" else "Gras_Klein", W(fx, -0.1, fz) * CFrame.Angles(0, a, 0), 0.75 * d.size)
				end
			end
		end
		if st >= 3 then
			gems(p, W(d.x + 0.4 * d.size, 2.6 * d.size * 1.25, d.z), d.size, d.tint)
			gems(p, W(d.x + math.cos(d.yaw) * 4 * d.size, 0, d.z + math.sin(d.yaw) * 4 * d.size), d.size * 0.8, 1 - d.tint)
		end
	end
	--- Felsbogen (Stein-Stufe 4): zwei Säulen aus Findlingen, Bogen aus verkanteten Blöcken, Moos, Kristalle.
	--- Füsse bei ±7 × size entlang der lokalen X-Achse (wie Config ParkTycoon getWalkInfo).
	local function arch(p, d, snowy: boolean?, stage: number?)
		local s = d.size
		local cf = W(d.x, 0, d.z) * CFrame.Angles(0, d.yaw, 0)
		local col = pick(ROCK, d.tint)
		for _, sx in { -1, 1 } do
			for k = 0, 2 do
				local w = (4.4 - k * 0.6) * s
				part(p, Vector3.new(w, 3.6 * s, w * 0.9), cf * CFrame.new(sx * 7 * s, (1.6 + k * 3.3) * s, 0) * CFrame.Angles(0.1 * k, k * 0.7 + sx, 0.08 * sx), col:Lerp(ROCK[(k % 4) + 1], 0.4), M.Rock, { shadow = true, collide = true, name = "ArchRock" })
			end
		end
		for i = 0, 4 do
			local a = math.rad(160 - i * 35)
			local x, y = math.cos(a) * 7 * s, 9.6 * s + math.sin(a) * 4.2 * s
			part(p, Vector3.new(4.6 * s, 3 * s, 3.8 * s), cf * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, a - math.pi / 2), col:Lerp(ROCK[((i + 1) % 4) + 1], 0.35), M.Rock, { shadow = true, name = "ArchRock" })
			part(p, Vector3.new(4.2 * s, 0.4 * s, 3.4 * s), cf * CFrame.new(math.cos(a) * 8.6 * s, 9.6 * s + math.sin(a) * 5.8 * s, 0) * CFrame.Angles(0, 0, a - math.pi / 2), if snowy then C.snow else pick(MOSS, (i * 0.27) % 1), if snowy then M.Snow else M.Grass, { name = if snowy then "SnowCap" else "Moss" })
		end
		if (stage or 4) >= 4 and not snowy then
			gems(p, cf * CFrame.new(-7 * s, 0, 2.6 * s), s, d.tint)
			gems(p, cf * CFrame.new(7 * s, 0, -2.6 * s), s * 0.8, 1 - d.tint)
		end
	end

	-- 21.12.2026 (Wunsch des Nutzers): Büsche, Gräser, Blumen, Fleisch und Knochen als Pixel-Modelle wie die Bäume
	local BUSHES = { "Busch_Rund", "Busch_Breit", "Busch_Dreier", "Busch_Dunkel", "Busch_Beeren", "Busch_Rund", "Busch_Blueten", "Busch_Dreier", "Busch_Herbst" }
	local BUSHES_LITE = { "BuschHandy_Gruen", "BuschHandy_Hell", "BuschHandy_Dunkel", "BuschHandy_Gruen", "BuschHandy_Hell", "BuschHandy_Herbst" }
	local GRASS = { "Gras_Klein", "Gras_Hoch", "Gras_Breit", "Gras_Klein", "Farn", "Gras_Dunkel", "Gras_Hoch", "Gras_Herbst" }
	local FLOWERS = { "Blumen_Rosa", "Blumen_Gelb", "Blumen_Weiss", "Blumen_Violett" }
	--- Futter der Fleischfresser: kniehoch, seit 21.12.2026 fest (ein unsichtbarer Block je Stück).
	local MEATS = { "Fleisch_Keule", "Knochen_Haufen", "Fleisch_Steak", "Knochen_Schaedel", "Fleisch_Gerippe", "Knochen_Brustkorb", "Fleisch_Rippen" }
	local function spot(d, y: number): CFrame
		return W(d.x, y, d.z) * CFrame.Angles(0, d.yaw, 0)
	end
	local function bush(p, d)
		pixel(p, pick(if lite then BUSHES_LITE else BUSHES, d.tint), spot(d, -0.15), 0.95 * d.size, 1.2, true)
	end
	local function flowers(p, d)
		pixel(p, pick(FLOWERS, d.tint), spot(d, -0.1), 0.9 * d.size)
	end
	local function tuft(p, d)
		pixel(p, pick(GRASS, d.tint), spot(d, -0.1), 0.85 * d.size)
	end
	local function meat(p, d)
		pixel(p, pick(MEATS, d.tint), spot(d, -0.12), 0.8 * d.size, 0.4, true)
	end

	--- Einfache Bäume und Büsche für den Handy-Modus (20.12.2026): gleiche Form und Farben, rund ein Viertel der Teile.
	local function treeLite(p, d)
		local rng = Random.new(math.floor(d.x * 31 + d.z * 17))
		local s = d.size
		local h = (11 + d.tint * 5) * s
		local bark = C.trunk:Lerp(C.trunkDark, rng:NextNumber(0, 0.6))
		local foot = WP(d.x, -0.4, d.z)
		local lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * 0.8 * s
		local mid = foot + Vector3.new(0, h * 0.5, 0) + lean * 0.35
		local top = foot + Vector3.new(0, h, 0) + lean
		rod(p, foot, mid, 1.15 * s, bark, M.Wood, { collide = true, name = "Trunk" })
		rod(p, mid, top, 0.8 * s, bark, M.Wood, { collide = true, name = "Trunk" })
		for i = 1, 3 do
			local a = d.yaw + i * 2.1
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			rod(p, foot + Vector3.new(0, 1.5 * s, 0) + dir * 0.8 * s, foot + dir * 3 * s, 0.5 * s, bark, M.Wood, { name = "Root" })
		end
		local leafBase = pick(C.leaf, d.tint)
		local shadow = leafBase:Lerp(rgb(30, 70, 30), 0.35)
		local lit = leafBase:Lerp(rgb(196, 236, 120), 0.35)
		ball(p, 10.5 * s, CFrame.new(top + Vector3.new(0, 1.8 * s, 0)), leafBase, M.Grass, { name = "Leaves" })
		ball(p, 9 * s, CFrame.new(top + Vector3.new(0, -0.8 * s, 0)), shadow, M.Grass, { name = "LeavesUnder" })
		for i = 1, 5 do
			local a = d.yaw + i * 1.26 + rng:NextNumber(-0.25, 0.25)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local from = mid:Lerp(top, 0.1 + i * 0.14)
			local to = from + out * (4.2 + rng:NextNumber(0, 1.4)) * s + Vector3.new(0, 2.8 * s, 0)
			rod(p, from, to, 0.38 * s, bark, M.Wood, { name = "Branch" })
			ball(p, rng:NextNumber(5.6, 7) * s, CFrame.new(to + Vector3.new(0, 0.6 * s, 0)), leafBase:Lerp(pick(C.leaf, rng:NextNumber()), 0.45), M.Grass, { name = "Leaves" })
		end
		for i = 1, 3 do
			local a = d.yaw + i * 2.1 + 0.6
			ball(p, 4.6 * s, CFrame.new(top + Vector3.new(math.cos(a) * 2.6 * s, 4.6 * s, math.sin(a) * 2.6 * s)), lit, M.Grass, { name = "LeavesLight" })
		end
	end
	local function pineLite(p, d)
		local s = d.size
		local h = 8 * s
		local foot = W(d.x, 0, d.z)
		cyl(p, 1 * s, h * 1.1, foot * CFrame.new(0, h * 0.55 - 0.3, 0), C.trunkDark, M.Wood, { collide = true, name = "Trunk" })
		local col = pick(C.pine, d.tint)
		for i = 0, 4 do
			local t = i / 4
			local r = (6.8 - t * 5.2) * s
			local cf = foot * CFrame.new(0, h * 0.42 + i * 3.8 * s, 0) * CFrame.Angles(0, d.yaw + i * 0.5, 0)
			coneTier(p, cf, r, 4.8 * s, col:Lerp(C.pine[3], t * 0.35), 7, { class = "WedgePart", name = "Needles" })
		end
		part(p, Vector3.new(0.7, 3.2, 0.7) * s, foot * CFrame.new(0, h * 0.42 + 18 * s, 0) * CFrame.Angles(0, math.rad(45), 0), col:Lerp(C.pine[3], 0.4), M.Grass, { name = "Top" })
	end
	-- 20.12.2026: Bäume aus den neuesten Modellen (alte Funktionen nur, falls die Modelle fehlen)
	local function treeAny(p, d)
		if not treeModel(p, d) then
			(if lite then treeLite else tree)(p, d)
		end
	end
	local function pineAny(p, d)
		if not pineModel(p, d) then
			(if lite then pineLite else pine)(p, d)
		end
	end
	local decorBuild = { tree = treeAny, pine = pineAny, rock = rock, bush = bush, flowers = flowers, tuft = tuft, formation = formation, arch = arch, meat = meat }
	local lakeDecor -- unten (braucht die Wasser-Helfer)

	---------------------------------------------------------------------------
	-- Gehege
	---------------------------------------------------------------------------

	local GATE = 13 -- halbe Tor-Öffnung (20.12.2026: breiter für die neuen Tore aus Shared/ParkKit, vorher 7)

	--- Bausatz-Stücke entlang einer Gehege-Seite: Länge der Stücke passend gestreckt, Pfeiler jedes `every`-te Stück.
	local function kitRun(p, a: Vector2, b: Vector2, segName: string, postName: string, every: number, o: any)
		local len = (b - a).Magnitude
		if len < 3 then
			return
		end
		local n = math.max(1, math.floor(len / 24 + 0.5))
		local seg = len / n
		local dir = (b - a).Unit
		local dir3 = Vector3.new(dir.X, 0, dir.Y)
		local so = table.clone(o)
		so.scale = seg / 24
		for i = 0, n - 1 do
			local m = a + dir * (seg * (i + 0.5))
			kit(p, segName, base * CFrame.fromMatrix(Vector3.new(m.X, G - 0.2, m.Y), dir3, Vector3.yAxis), so)
		end
		for i = 0, n, every do
			local q = a + dir * (seg * i)
			kit(p, postName, base * CFrame.fromMatrix(Vector3.new(q.X, G - 0.2, q.Y), dir3, Vector3.yAxis), o)
		end
		if n % every ~= 0 then
			kit(p, postName, base * CFrame.fromMatrix(Vector3.new(b.X, G - 0.2, b.Y), dir3, Vector3.yAxis), o)
		end
	end

	--- Schrift auf einem Bausatz-Schild (Fläche Back = lokale +Z-Seite, Front = -Z).
	local function kitText(m: Model, partName: string, face: Enum.NormalId, text: string, color: Color3)
		local board = m:FindFirstChild(partName)
		if not (board and board:IsA("BasePart")) then
			return
		end
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.PixelsPerStud = 30
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.LightInfluence = 0.3
		gui.MaxDistance = 250
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = color
		l.Text = text
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = rgb(120, 70, 20)
		st.Parent = l
		l.Parent = gui
		gui.Parent = board
	end
	local function kitGate(p, name: string, z1: number, scale: number)
		local m = kit(p, name, W(0, -0.2, z1), { scale = scale, collide = true, light = lite })
		kitText(m, "Schild", Enum.NormalId.Back, "DINO PARK", rgb(150, 86, 30))
		kitText(m, "SchildInnen", Enum.NormalId.Front, "DINO PARK", rgb(150, 86, 30))
		return m
	end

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
		-- Eingang: kleines Holztor (Shared/ParkKit GateWood)
		kitGate(p, "GateWood", z1, 0.66)
	end

	--- Holzzaun (20.12.2026, Wunsch des Nutzers: schönes Geländer): Latten mit Kreuzstreben und Bronze-Beschlag,
	--- Pfosten auf Steinsockel mit Goldkappe und Kristallspitze (Shared/ParkKit Fence/FencePost), Holztor.
	local function fenceWood(p, x0, x1, z0, z1)
		sides(x0, x1, z0, z1, function(a, b)
			kitRun(p, a, b, "Fence", "FencePost", 1, { light = lite, collide = true })
		end)
		kitGate(p, "GateWood", z1, 0.8)
	end

	--- Steinmauer (20.12.2026, Wunsch des Nutzers: coole Mauern aus Blender): Quader mit Bronzebändern und Runen,
	--- achteckige Pfeiler mit Goldkrone, Kristallen und Hörnern, Steintor mit Bogen (Shared/ParkKit Wall/Pillar/GateStone).
	local function fenceStone(p, x0, x1, z0, z1)
		sides(x0, x1, z0, z1, function(a, b)
			kitRun(p, a, b, "Wall", "Pillar", if lite then 3 else 2, { light = true, collide = true })
		end)
		kitGate(p, "GateStone", z1, 0.72)
	end

	--- Teil einer Pixel-Mauer (Shared/ParkPixelWalls): grosse Quader sind fest und werfen Schatten, Zierteile nicht.
	local function wallPiece(p, name: string, cf: CFrame, scale: number, stretch: number?): Model
		local m, n = ParkPixel.place(name, cf, scale, p, { shadow = if lite then nil else 6, solid = 12, stretch = stretch })
		built += n
		breathe()
		return m
	end
	--- Seiten des Geheges mit Stücken zu 24 Studs, +Z zeigt nach aussen. gx = halbe Breite, die das Tor vorne einnimmt.
	--- piece(cf, stretch, len, i) je Stück, post(cf, main) je Stossstelle (Ecken nur einmal, am Tor keine; main = jede
	--- zweite Stelle und die Ecken).
	local function wallRuns(x0, x1, z0, z1, gx: number, piece, post)
		local seen = {}
		local function stretchOf(a: Vector2, b: Vector2, inward: Vector2)
			local n = math.max(1, math.floor((b - a).Magnitude / 24 + 0.5))
			local len = (b - a).Magnitude / n
			local out = Vector3.new(-inward.X, 0, -inward.Y)
			local right = Vector3.yAxis:Cross(out)
			local function at(q: Vector2): CFrame
				return base * CFrame.fromMatrix(Vector3.new(q.X, G - 0.2, q.Y), right, Vector3.yAxis)
			end
			for i = 1, n do
				piece(at(a:Lerp(b, (i - 0.5) / n)), len / 24, len, i)
			end
			for i = 0, n do
				local q = a:Lerp(b, i / n)
				local key = `{math.round(q.X)}/{math.round(q.Y)}`
				if not seen[key] and not (math.abs(q.Y - z1) < 1 and math.abs(q.X) < gx + 1) then
					seen[key] = true
					post(at(q), i % 2 == 0 or i == n)
				end
			end
		end
		-- Am grossen See endet die Mauer mit einem Mast am Ufer und geht drüben weiter (auf Parkstufe 5 läuft sie durch den See).
		local function run(a: Vector2, b: Vector2, inward: Vector2)
			local steps = math.ceil((b - a).Magnitude)
			local from: Vector2? = nil
			local last = a
			for i = 0, steps do
				local q = a:Lerp(b, i / steps)
				local dry = not T.inBigLake(q.X, q.Y, 7)
				if dry then
					from = from or q
					last = q
				end
				if from and (not dry or i == steps) then
					if (last - from).Magnitude >= 9 then
						stretchOf(from, last, inward)
					end
					from = nil
				end
			end
		end
		run(Vector2.new(x0, z1), Vector2.new(-gx, z1), Vector2.new(0, -1))
		run(Vector2.new(gx, z1), Vector2.new(x1, z1), Vector2.new(0, -1))
		run(Vector2.new(x0, z0), Vector2.new(x0, z1), Vector2.new(1, 0))
		run(Vector2.new(x1, z0), Vector2.new(x1, z1), Vector2.new(-1, 0))
		run(Vector2.new(x0, z0), Vector2.new(x1, z0), Vector2.new(0, 1))
	end
	--- Drehender Leuchtwürfel mit Scheinwerfer.
	local function beacon(p, cf: CFrame, size: number, color: Color3, range: number, angle: number, brightness: number, phase: number)
		local cube = part(p, Vector3.new(size, size, size), cf, color, M.Neon, { name = "Beacon" })
		local spot = Instance.new("SpotLight")
		spot.Color = color
		spot.Range = range
		spot.Angle = angle
		spot.Brightness = brightness
		spot.Face = Enum.NormalId.Front
		spot.Parent = cube
		table.insert(anim.beacons, { part = cube, phase = phase })
	end

	--- Stufe 4 "Elektrozaun" (21.12.2026, Wunsch des Nutzers: im Pixel-Stil): Sandsteinsockel mit Warnstreifen, Gitter,
	--- Leuchtdrähte innen, Tesla-Masten mit Leuchtkugel, Tor aus zwei grossen Tesla-Türmen mit Balken und Schild.
	local function fenceElectric(p, x0, x1, z0, z1)
		local spark = rgb(201, 243, 255)
		local function sparks(m: Model)
			if lite then
				return
			end
			for _, c in m:GetChildren() do
				if c:IsA("BasePart") and c.Color == spark then
					table.insert(anim.wires, { part = c, dim = 0 })
				end
			end
		end
		wallRuns(x0, x1, z0, z1, GATE + 5, function(cf, stretch, len, i)
			wallPiece(p, if lite then "ZaunHandy_Feld" else "Zaun_Feld", cf, 1, stretch)
			-- fest bis oben (das Gitter selbst ist zu dünn)
			part(p, Vector3.new(len, 14, 1.4), cf * CFrame.new(0, 7, 0), C.steel, M.SmoothPlastic, { name = "Collider", transparency = 1, collide = true })
			for k, y in { 4.8, 9.38, 7.05, 11.63 } do
				if not lite or k <= 2 then
					local wire = part(p, Vector3.new(len, 0.22, 0.22), cf * CFrame.new(0, y, -1.5), C.wire, M.Neon, { name = "Wire" })
					table.insert(anim.wires, { part = wire, dim = 0 })
				end
			end
			local top = part(p, Vector3.new(len, 0.26, 0.26), cf * CFrame.new(0, 14.75, -2.1), C.wire, M.Neon, { name = "Wire" })
			table.insert(anim.wires, { part = top, dim = 0 })
			if i % 2 == 1 and not lite then
				wallPiece(p, "Zaun_Warnung", cf * CFrame.new(6 * stretch, 5.2, 0.5), 1)
			end
		end, function(cf, main)
			if main then
				sparks(wallPiece(p, if lite then "ZaunHandy_Mast" else "Zaun_Mast", cf, 0.92))
			else
				wallPiece(p, "Zaun_Pfosten", cf, 1)
			end
		end)
		for _, sx in { -1, 1 } do
			local m = wallPiece(p, "Zaun_Torturm", W(sx * (GATE + 5), -0.2, z1), 1)
			sparks(m)
			local core = part(p, Vector3.new(1, 1, 1), W(sx * (GATE + 5), 31.4, z1), C.wire, M.Neon, { name = "Core" })
			light(core, C.wire, 24, 0.7)
			beacon(p, W(sx * 10.95, 24.4, z1), 1.5, rgb(255, 150, 40), 40, 50, 1.2, if sx < 0 then 0 else math.pi)
		end
		wallPiece(p, "Zaun_Torbalken", W(0, 16.3, z1), 1)
		sign(p, W(0, 20.05, z1), Vector3.new(21, 4.5, 3.2), "DINO PARK", "Enter at your own risk", rgb(42, 38, 44), C.warnYellow, M.SmoothPlastic)
	end

	--- Stufe 5 "Titanen-Festung" (14.12.2026, Wunsch des Nutzers: "richtig krasses Gehege am Schluss"; 21.12.2026 im
	--- Pixel-Stil neu): Basaltmauer mit Zinnen, Lava-Rissen und Lava-Rinne innen, Banner aussen, Wachtürme mit Stufendach
	--- und drehenden Suchscheinwerfern, Torhaus mit Feuerschalen und riesigem T-Rex-Schädel über dem Tor.
	local function fenceFortress(p, x0, x1, z0, z1)
		local lava = rgb(255, 112, 30)
		local count = 0
		wallRuns(x0, x1, z0, z1, GATE + 6, function(cf, stretch, _, i)
			count += 1
			wallPiece(p, if lite then "BurgHandy_Mauer" elseif i % 2 == 1 then "Burg_Mauer_A" else "Burg_Mauer_B", cf, 1, stretch)
			if i % 2 == 1 then
				wallPiece(p, "Burg_Banner", cf * CFrame.new(0, 4, 2.75), 1)
			end
			if count % 3 == 1 then
				local glow = part(p, Vector3.new(2, 0.4, 0.4), cf * CFrame.new(0, 0.35, -4.05), lava, M.Neon, { name = "Lava" })
				light(glow, lava, 18, 0.9)
			end
		end, function() end)
		local function tower(x: number, z: number, scale: number, phase: number, full: boolean?)
			wallPiece(p, if lite and not full then "BurgHandy_Turm" else "Burg_Turm", W(x, -0.2, z), scale)
			beacon(p, W(x, 22.9 * scale, z), 2.2 * scale, rgb(255, 228, 170), 70, 28, 2.2, phase)
		end
		-- Wachtürme: vier Ecken, hinten Mitte, Seiten Mitte
		tower(x0, z0, 0.9, 0)
		tower(x1, z0, 0.9, 1.6)
		tower(x0, z1, 0.9, 3.1)
		tower(x1, z1, 0.9, 4.7)
		tower((x0 + x1) / 2, z0, 1, 2.2)
		tower(x0, (z0 + z1) / 2, 0.9, 5.5)
		tower(x1, (z0 + z1) / 2, 0.9, 0.8)
		-- Torhaus
		for _, sx in { -1, 1 } do
			tower(sx * (GATE + 6), z1, 1.05, if sx < 0 then 1.1 else 4.2, true)
			local fx, fz = sx * (GATE + 2.4), z1 - 8.5 -- innen, damit die Kauf-Schilder frei bleiben
			wallPiece(p, "Burg_Feuerschale", W(fx, -0.2, fz), 1)
			local coal = part(p, Vector3.new(2, 0.4, 2), W(fx, 4.4, fz), lava, M.Neon, { name = "Coals" })
			local fire = Instance.new("Fire")
			fire.Size = 5
			fire.Heat = 12
			fire.Color = rgb(255, 120, 30)
			fire.SecondaryColor = rgb(255, 220, 80)
			fire.Parent = coal
			light(coal, rgb(255, 150, 60), 26, 1.4)
		end
		wallPiece(p, "Burg_Torbogen", W(0, -0.2, z1), 1)
		sign(p, W(0, 13.75, z1), Vector3.new(17.6, 3.1, 1.5), "TITAN FORTRESS", "Dino Park", rgb(59, 49, 45), rgb(255, 206, 92), M.SmoothPlastic)
		wallPiece(p, "Burg_Schaedel", W(0, 25.2, z1 + 1), 1)
		local glow = part(p, Vector3.new(1, 0.6, 1), W(0, 28, z1 + 8), lava, M.Neon, { name = "MouthGlow" })
		light(glow, lava, 14, 0.25)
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
			local yaw, sc = rng:NextNumber(0, 6), rng:NextNumber(0.95, 1.15)
			-- (ein Büschel ist breiter als die alten Halme: jedes zweite reicht, am Handy jedes dritte)
			if i % (if lite then 3 else 2) == 0 then
				pixel(p, if i % 4 == 0 and not lite then "Schilf" else "Schilf_Klein", W(x, -2.2, z) * CFrame.Angles(0, yaw, 0), sc)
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
		if stage >= 5 then
			-- 20.12.2026 See-Paradies: zwei Inseln mit Baum und Findling, Seerosen-Teppich, Glühwürmchen
			for k, off in { Vector2.new(-0.32, 0.12), Vector2.new(0.28, -0.3) } do
				local ix, iz2 = cx + off.X * r, cz + off.Y * r
				local ir = 4.5 + k
				cyl(p, ir, 1.2, W(ix, WL - 0.2, iz2), rgb(226, 206, 160), M.Sand, { name = "Island", collide = true })
				cyl(p, ir * 0.8, 0.8, W(ix, WL + 0.5, iz2), rgb(120, 184, 70), M.Grass, { name = "IslandGrass", collide = true })
				if not baum(p, if k == 1 then "Baum_Rund" else "Baum_Urzeit", ix, iz2, 0.3, k * 2, false) then
					ball(p, 5, W(ix, 4, iz2), C.leaf[k], M.Grass)
				end
				boulder(p, ix + ir * 0.5, iz2 - ir * 0.4, 0.4, k, 0.6, "moss")
			end
			lilies(p, cx, cz, r, 14, 77)
			local flies = part(p, Vector3.new(r * 1.6, 1, r * 1.6), W(cx, 3, cz), C.foam, M.SmoothPlastic, { name = "Fireflies", transparency = 1 })
			emitter(flies, {
				Texture = SPARKLE, Rate = 6, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 1.5),
				SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.5, 0), LightEmission = 1,
				Color = ColorSequence.new(rgb(255, 250, 150), rgb(180, 255, 140)),
			})
		end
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
				local cs = 0.36 + 0.13 * (k % 3)
				pixel(p, pick(BUSHES_LITE, (k * 0.37) % 1), W(cl.X + math.cos(a) * rr * 0.6 - d.X * 2, 4 + (k % 4) * 6 - 1.8 * cs, cl.Y + math.sin(a) * rr * 0.6 - d.Y * 2) * CFrame.Angles(0, a, 0), cs)
			end
		end
	end

	---------------------------------------------------------------------------
	-- Eiszeit-Ecke
	---------------------------------------------------------------------------

	local function crystal(p, x, y, z, h, yaw, tilt)
		local cf = W(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
		local c = part(p, Vector3.new(h * 0.3, h, h * 0.3), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0), C.crystal, M.Glass, { name = "Crystal", transparency = 0.25, reflectance = 0.05 })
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
			local n = if lite then 5 else math.max(7, math.floor(r * 1.6))
			local cf = foot * CFrame.new(0, y, 0) * CFrame.Angles(0, yaw + i * 0.4, 0)
			coneTier(p, cf, r, 3.6 * s, C.pine[2]:Lerp(C.pine[1], i * 0.15), n, { class = "WedgePart", name = "Needles", shadow = true })
			-- Schnee auf der Schräge (etwas kleiner, leicht darüber)
			coneTier(p, cf * CFrame.new(0, 0.55 * s, 0) * CFrame.Angles(0, math.pi / n, 0), r * 0.78, 2.6 * s, C.snow, n, { class = "WedgePart", name = "Snow", material = M.Snow })
		end
		cyl(p, 0.6 * s, 2.4 * s, foot * CFrame.new(0, h * 0.55, 0), C.trunkDark, M.Wood, { collide = true, name = "Trunk" })
		part(p, Vector3.new(0.8, 2.6, 0.8) * s, foot * CFrame.new(0, h * 0.55 + 4 * 3 * s + 2.8 * s, 0) * CFrame.Angles(0, math.rad(45), 0), C.snow, M.Snow, { name = "Top" })
	end
	local function snowBush(p, x: number, z: number, s: number)
		pixel(p, if lite then "BuschHandy_Schnee" elseif (x + z) % 2 < 1 then "Busch_Schnee" else "Busch_Schnee_Breit", W(x, -0.15, z) * CFrame.Angles(0, x, 0), 0.85 * s, 1.2, true)
	end
	local function snowRock(p, x: number, z: number, s: number, yaw: number)
		part(p, Vector3.new(3, 2.2, 2.6) * s, W(x, 0.6 * s, z) * CFrame.Angles(0.2, yaw, 0.15), C.rockDark, M.Rock, { name = "Rock", collide = true })
		part(p, Vector3.new(2.8, 0.6, 2.4) * s, W(x, 1.75 * s, z) * CFrame.Angles(0.2, yaw, 0.15), C.snow, M.Snow, { name = "SnowCap" })
	end

	--- Seen über den ganzen Park (20.12.2026): Ufer gewellt wie das Terrain (T.lakeEdge). Gefroren: Risse,
	--- verschneite Steine und Kristalle am Ufer statt Seerosen und Schilf.
	lakeDecor = function(p, l, frozen: boolean?)
		local rng = Random.new(math.floor(l.x * 7 + l.z))
		local nStones = 8 + math.floor(l.r / 2)
		for i = 1, nStones do
			local a = (i / nStones) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local rr = T.lakeEdge(l, a) + rng:NextNumber(0.5, 3)
			local x, z = l.x + math.cos(a) * rr, l.z + math.sin(a) * rr
			if frozen then
				if i % 2 == 0 then
					boulder(p, x, z, rng:NextNumber(0.35, 0.6), a, rng:NextNumber(), "snow")
				end
			else
				local sz = rng:NextNumber(0.8, 1.8)
				part(p, Vector3.new(1.6, 1, 1.3) * sz, W(x, -0.1, z) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), a, rng:NextNumber(-0.4, 0.4)), C.rock:Lerp(C.rockDark, rng:NextNumber()), M.Slate, { name = "ShoreStone" })
			end
		end
		if frozen then
			for i = 1, 6 + math.floor(l.r / 4) do
				local a = i * 1.1 + rng:NextNumber(-0.2, 0.2)
				local len = T.lakeEdge(l, a) * rng:NextNumber(0.35, 0.8)
				beam(p, WP(l.x + math.cos(a) * len * 0.1, -0.45, l.z + math.sin(a) * len * 0.1), WP(l.x + math.cos(a) * len, -0.45, l.z + math.sin(a) * len), 0.12, 0.05, rgb(235, 250, 255), M.SmoothPlastic, { name = "Crack", transparency = 0.2 })
			end
			for i = 1, 2 + math.floor(l.r / 8) do
				local a = i * 2.4 + 0.5
				local rr = T.lakeEdge(l, a) + 2
				for k = 1, 3 do
					crystal(p, l.x + math.cos(a) * rr + rng:NextNumber(-1, 1), 0, l.z + math.sin(a) * rr + rng:NextNumber(-1, 1), rng:NextNumber(2, 3.6), rng:NextNumber(0, 6), rng:NextNumber(-0.35, 0.35))
				end
			end
			return
		end
		ripples(p, l.x, l.z, l.r * 0.85, 6 + math.floor(l.r / 3))
		lilies(p, l.x, l.z, l.r * 0.8, 2 + math.floor(l.r / 4), math.floor(l.x + l.z * 3))
		if l.r > 10 then
			reeds(p, l.x, l.z, l.r * 0.92, 6 + math.floor(l.r / 3), math.floor(l.x * 3 + l.z))
		end
	end

	---------------------------------------------------------------------------
	-- Grosser Dino-See (15.12.2026, Wunsch des Nutzers): immer da. Terrain (Becken, Strand) baut der Server.
	-- Zusatz-Parks: gleicher Steg in den Farben des Themas; `theme.dryLake` lässt Schilf und Seerosen weg.
	-- Hier: Holzsteg bis nahe an die Seemitte, Schilf, Seerosen, Ufersteine, Treibholz, Wellen, Schild.
	---------------------------------------------------------------------------

	local BL = T.bigLake
	-- Wasserspiegel relativ zum sichtbaren Boden (bigLake.water ist schon die sichtbare Höhe)
	local BW = BL.water - G
	local function lakePoint(a: number, off: number): (number, number)
		local rr = T.lakeRadius(a) + off
		return BL.x + math.cos(a) * rr, BL.z + math.sin(a) * rr
	end
	local dockAngle = math.atan2(BL.dockDir.Y, BL.dockDir.X)
	local function awayFromDock(a: number, w: number): boolean
		return math.abs((a - dockAngle + math.pi) % (2 * math.pi) - math.pi) > w
	end

	local function bigLake(p)
		local rng = Random.new(1515)
		local dryLake = theme ~= nil and theme.dryLake == true
		-- Schilf in Büscheln an der Wasserlinie
		for _ = 1, if dryLake then 0 else 18 do
			local a = rng:NextNumber(0, math.pi * 2)
			if awayFromDock(a, 0.4) then
				for k = if lite then 2 else 1, if lite then 2 else rng:NextInteger(2, 3) do
					local x, z = lakePoint(a + (k - 2) * 0.09 + rng:NextNumber(-0.02, 0.02), rng:NextNumber(-2.2, 0.4))
					pixel(p, if k == 2 then "Schilf" else "Schilf_Klein", W(x, BW - 0.9, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(0.95, 1.2))
				end
			end
		end
		-- Seerosen-Felder in zwei Buchten (dem Steg gegenüber)
		for _, bay in { dockAngle + 2.4, dockAngle - 2.2 } do
			for i = 1, if dryLake then 0 else 9 do
				local a = bay + rng:NextNumber(-0.3, 0.3)
				local x, z = lakePoint(a, -rng:NextNumber(2.5, 9))
				local d = rng:NextNumber(1.8, 3.2)
				cyl(p, d / 2, 0.12, W(x, BW + 0.06, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), C.lily:Lerp(C.leaf[4], rng:NextNumber(0, 0.4)), M.SmoothPlastic, { name = "LilyPad" })
				if i % 3 == 0 then
					for k = 1, 6 do
						local pa = k * 1.05
						part(p, Vector3.new(0.32, 0.5, 0.75), W(x + math.cos(pa) * 0.3, BW + 0.42, z + math.sin(pa) * 0.3) * CFrame.Angles(0, -pa, 0) * CFrame.Angles(math.rad(32), 0, 0), if i % 2 == 0 then C.lotus else rgb(255, 250, 245), M.SmoothPlastic, { name = "Petal" })
					end
					ball(p, 0.42, W(x, BW + 0.5, z), rgb(255, 220, 80), M.Neon, { name = "LotusHeart" })
				end
			end
		end
		-- Ufersteine in Gruppen (halb im Sand), Treibholz
		for g = 1, 14 do
			local a = (g / 14) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			if awayFromDock(a, 0.3) then
				for k = 1, rng:NextInteger(2, 4) do
					local x, z = lakePoint(a + rng:NextNumber(-0.06, 0.06), -rng:NextNumber(-1, 3.5))
					local s = rng:NextNumber(0.7, 2)
					part(p, Vector3.new(1.7, 1.1, 1.4) * s, W(x, BW + 0.1 + k * 0.05, z) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), C.rock:Lerp(C.rockDark, rng:NextNumber()), M.Slate, { name = "ShoreStone" })
				end
			end
		end
		for _, a in { dockAngle + 1.3, dockAngle - 1.6, dockAngle + 3.6 } do
			local x, z = lakePoint(a, -3)
			local dir = Vector2.new(-math.sin(a), math.cos(a))
			rod(p, WP(x - dir.X * 3.5, BW + 0.5, z - dir.Y * 3.5), WP(x + dir.X * 3.5, BW + 0.8, z + dir.Y * 3.5), 0.8, C.trunk, M.Wood, { name = "Driftwood", shadow = true })
		end
		-- Wellen auf dem Wasser
		for i = 1, 22 do
			local a = i * 2.4
			local x, z = lakePoint(a, -(4 + (i * 7) % 20))
			local rp = part(p, Vector3.new(1.2 + i % 4, 0.05, 0.25), W(x, BW + 0.04, z) * CFrame.Angles(0, a, 0), rgb(220, 250, 255), M.SmoothPlastic, { name = "Ripple", transparency = 0.45 })
			table.insert(anim.foam, { part = rp, base = rp.CFrame, phase = a })
		end

		-- Holzsteg vom Ufer bis nahe an die Seemitte
		local start, stop = T.dockLine()
		local dir = BL.dockDir
		local side = Vector2.new(-dir.Y, dir.X)
		local hw = BL.dockWidth / 2
		local deckY = BW + 1.4
		local walkEnd = stop + dir * (BL.dockHead / 2)
		local len = (start - walkEnd).Magnitude
		local n = math.floor(len / 1.25)
		for i = 0, n do
			local q = start:Lerp(walkEnd, i / n)
			local y = deckY + if i == 0 then -0.2 else 0
			beam(p, WP(q.X - side.X * hw, y, q.Y - side.Y * hw), WP(q.X + side.X * hw, y, q.Y + side.Y * hw), 1.1, 0.3, C.woodLight:Lerp(C.wood, ((i * 7) % 5) / 5), M.WoodPlanks, { name = "Plank", shadow = true, collide = true })
		end
		-- Längsbalken unter den Planken
		for _, sd in { -1, 1 } do
			local o = side * sd * (hw - 0.4)
			beam(p, WP(start.X + o.X, deckY - 0.4, start.Y + o.Y), WP(walkEnd.X + o.X, deckY - 0.4, walkEnd.Y + o.Y), 0.4, 0.45, C.woodDark, M.Wood, { name = "Stringer" })
		end
		-- Plattform am Ende (quer verlegte Planken)
		local hh = BL.dockHead / 2
		local m = math.floor(BL.dockHead / 1.25)
		for i = 0, m do
			local q = stop + dir * (-hh + BL.dockHead * i / m)
			beam(p, WP(q.X - side.X * hh, deckY, q.Y - side.Y * hh), WP(q.X + side.X * hh, deckY, q.Y + side.Y * hh), 1.1, 0.3, C.woodLight:Lerp(C.wood, ((i * 3) % 4) / 4), M.WoodPlanks, { name = "Plank", shadow = true, collide = true })
		end
		-- Pfähle ins Wasser (lang, der See-Grund verdeckt den Rest)
		local function pile(q: Vector2, tall: number)
			cyl(p, 0.42, 12 + tall, W(q.X, deckY - 6 + tall / 2, q.Y), C.woodDark, M.Wood, { name = "DockPost", shadow = true })
			cyl(p, 0.46, 0.25, W(q.X, BW + 0.05, q.Y), C.foam, M.SmoothPlastic, { name = "PostFoam", transparency = 0.5 })
		end
		local posts = math.floor((start - walkEnd).Magnitude / 4)
		for i = 1, posts do
			local q = start:Lerp(walkEnd, i / posts)
			for _, sd in { -1, 1 } do
				pile(q + side * sd * (hw + 0.1), 0)
			end
		end
		local railTop = deckY + 2.6
		local corners = {}
		for _, f in { -1, 1 } do
			for _, sd in { -1, 1 } do
				local q = stop + dir * (f * hh) + side * (sd * hh)
				table.insert(corners, q)
				pile(q, 2.8)
			end
		end
		-- Geländer an der Plattform (drei Seiten, zum Ufer hin offen)
		local farL, farR = stop - dir * hh - side * hh, stop - dir * hh + side * hh
		local nearL, nearR = stop + dir * hh - side * hh, stop + dir * hh + side * hh
		for _, e in { { farL, farR }, { farL, nearL }, { farR, nearR } } do
			beam(p, WP(e[1].X, railTop - 0.2, e[1].Y), WP(e[2].X, railTop - 0.2, e[2].Y), 0.35, 0.3, C.wood, M.Wood, { name = "Rail", shadow = true })
			beam(p, WP(e[1].X, railTop - 1.3, e[1].Y), WP(e[2].X, railTop - 1.3, e[2].Y), 0.25, 0.25, C.rope, M.Fabric, { name = "Rope" })
		end
		-- Seil-Geländer am Steg
		for _, sd in { -1, 1 } do
			local o = side * sd * (hw + 0.1)
			local a, b = start + o, walkEnd + o
			for i = 0, posts do
				local q = a:Lerp(b, i / posts)
				cyl(p, 0.2, 2.2, W(q.X, deckY + 1.1, q.Y), C.woodDark, M.Wood, { name = "RailPost" })
			end
			beam(p, WP(a.X, deckY + 2.1, a.Y), WP(b.X, deckY + 2.1, b.Y), 0.22, 0.22, C.rope, M.Fabric, { name = "Rope" })
		end
		-- Laternen an den äusseren Ecken, Bank, Rettungsring
		for _, q in { farL, farR } do
			cyl(p, 0.16, 2.4, W(q.X, railTop + 1.2, q.Y), C.steelDark, M.Metal, { name = "LampPost" })
			local lamp = part(p, Vector3.new(0.9, 1.2, 0.9), W(q.X, railTop + 2.9, q.Y), rgb(255, 214, 140), M.Neon, { name = "DockLamp", transparency = 0.1 })
			part(p, Vector3.new(1.2, 0.25, 1.2), W(q.X, railTop + 3.6, q.Y), C.steelDark, M.Metal, { name = "LampCap" })
			light(lamp, rgb(255, 200, 120), 22, 0.8)
		end
		local benchAt = stop - dir * (hh - 1.6)
		local by = math.atan2(-dir.X, -dir.Y)
		part(p, Vector3.new(4.6, 0.3, 1.2), W(benchAt.X, deckY + 1.3, benchAt.Y) * CFrame.Angles(0, by, 0), C.woodLight, M.WoodPlanks, { name = "Bench", shadow = true })
		part(p, Vector3.new(4.6, 1, 0.25), W(benchAt.X, deckY + 2, benchAt.Y) * CFrame.Angles(0, by, 0) * CFrame.new(0, 0, -0.6), C.wood, M.WoodPlanks, { name = "BenchBack" })
		for _, sx in { -1.9, 1.9 } do
			part(p, Vector3.new(0.3, 1.2, 1), W(benchAt.X, deckY + 0.7, benchAt.Y) * CFrame.Angles(0, by, 0) * CFrame.new(sx, 0, 0), C.woodDark, M.Wood, { name = "BenchLeg" })
		end
		do
			local q = farR + dir * 2.5
			local ringCf = W(q.X, railTop - 0.9, q.Y) * CFrame.Angles(0, math.atan2(-side.X, -side.Y), 0)
			for k = 0, 9 do
				local a = k / 10 * math.pi * 2
				part(p, Vector3.new(0.55, 0.55, 1.05), ringCf * CFrame.new(math.cos(a) * 1.2, math.sin(a) * 1.2, 0.3) * CFrame.Angles(0, 0, a), if k % 2 == 0 then rgb(240, 70, 60) else rgb(250, 250, 250), M.SmoothPlastic, { name = "Lifebuoy" })
			end
		end
		-- Holzschild am Steg-Anfang
		local signAt = start + dir * 2.5 + side * (hw + 2)
		local yaw = math.atan2(dir.X, dir.Y)
		for _, sd in { -1.6, 1.6 } do
			local q = signAt + side * sd
			cyl(p, 0.22, 4.4, W(q.X, 2.2 + BW + 1, q.Y), C.woodDark, M.Wood, { name = "SignPost" })
		end
		sign(p, W(signAt.X, BW + 4.8, signAt.Y) * CFrame.Angles(0, yaw, 0), Vector3.new(4.6, 1.8, 0.3), if theme then theme.lakeTitle else "DINO-SEE", nil, C.wood, rgb(255, 245, 220))
	end

	--- Entfernt Teile, die im grossen See stehen würden (Zaun, Randsteine, Pflöcke laufen am Wasser aus).
	local invBase = base:Inverse()
	local function pruneLake(g: Instance)
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") then
				local lp = invBase * d.Position
				if T.inBigLake(lp.X, lp.Z, 1.5) then
					d:Destroy()
				end
			end
		end
	end

	local stateArea = 1 -- Parkstufe des laufenden Aufbaus (für Seen im Schnee)
	local function iceStage(p, stage: number, iz)
		local rng = Random.new(900 + stage)
		local w, d = iz.x1 - iz.x0, iz.z1 - iz.z0
		local function free(x: number, z: number, m: number): boolean
			if iz.lakeR > 0 and (x - iz.lakeX) ^ 2 + (z - iz.lakeZ) ^ 2 < (iz.lakeR + m) ^ 2 then
				return false
			end
			-- 20.12.2026: nur im Schnee (weicher Rand, T.snowMask) und nicht auf den Seen des Parks
			if T.snowMask(iz, x, z) > 0.92 then
				return false
			end
			for _, l in T.getLakes() do
				if l.level <= stateArea and (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.r * 1.25 + m) ^ 2 then
					return false
				end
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
				local sz, yaw = rng:NextNumber(0.8, 1.35), rng:NextNumber(0, 6)
				local name = if i % 4 == 0 then "Baum_Rund" elseif i % 4 == 2 then "Baum_Urzeit" else "Baum_Hoch"
				if not baum(p, name, x, z, 0.34 + 0.24 * sz, yaw, true) then
					snowPine(p, x, z, sz, yaw)
				end
			end
		end
		for i = 1, 5 + stage * 3 do
			local x, z = rng:NextNumber(iz.x0 + 3, iz.x1 - 3), rng:NextNumber(iz.z0 + 3, iz.z1 - 3)
			if free(x, z, 4) then
				if i % 3 == 0 then
					boulder(p, x, z, rng:NextNumber(0.7, 1.4), rng:NextNumber(0, 6), rng:NextNumber(), "snow")
				else
					snowBush(p, x, z, rng:NextNumber(0.8, 1.3))
				end
			end
		end
		-- Schild an der Ecke zur Park-Mitte
		local sx, sz = iz.x0 + 3, iz.z1 - 3
		cyl(p, 0.3, 5, W(sx, 2.2, sz), C.woodDark, M.Wood)
		sign(p, W(sx, 4.4, sz) * CFrame.Angles(0, math.rad(-45), 0), Vector3.new(6.4, 1.8, 0.3), "ICE AGE CORNER", nil, C.woodLight, rgb(40, 90, 140))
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
		if stage >= 5 then
			-- 20.12.2026 Eis-Königreich: Polarlicht über der Ecke, Kristall-Türme, Mammut-Stosszähne als Tor
			local cx, cz = (iz.x0 + iz.x1) / 2 + w * 0.1, (iz.z0 + iz.z1) / 2 - d * 0.1
			for k = 1, 5 do
				local band = part(p, Vector3.new(w * 0.9, 9, 0.4), W(cx, 58 + k * 4, cz - d * 0.25 + k * 6) * CFrame.Angles(math.rad(8), math.rad(-35 + k * 6), 0), if k % 2 == 0 then rgb(120, 255, 200) else rgb(150, 140, 255), M.Neon, { name = "Aurora", transparency = 0.7 })
				band.CastShadow = false
				table.insert(anim.aurora, { part = band, base = band.CFrame, phase = k * 1.3 })
			end
			for k = 1, 4 do
				local a = k * 1.4
				local tx, tz = iz.caveX - 24 + math.cos(a) * 10, iz.caveZ + 22 + math.sin(a) * 10
				if free(tx, tz, 3) then
					for j = 1, 3 do
						crystal(p, tx + j * 0.8, 0, tz - j * 0.6, 7 + j * 3 + k, a + j, math.rad(6 * j))
					end
				end
			end
			local gx, gz = iz.x0 + w * 0.42, iz.z0 + d * 0.84
			if free(gx, gz, 4) then
				for _, sd in { -1, 1 } do
					local root = WP(gx + sd * 4, 0, gz)
					local mid = root + Vector3.new(sd * 2.5, 7, 0)
					local tip = mid + Vector3.new(-sd * 3.6, 4, 0)
					rod(p, root, mid, 0.9, rgb(240, 230, 205), M.SmoothPlastic, { name = "Tusk", shadow = true })
					rod(p, mid, tip, 0.6, rgb(248, 240, 220), M.SmoothPlastic, { name = "Tusk" })
				end
			end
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
				-- 20.12.2026: Steinschild im Stil der Kauf-Felder (Shared/ParkKit PadSign)
				local m = kit(p, "PadSign", W(x0 + 4, -0.2, z0 + 4) * CFrame.Angles(0, math.rad(-135), 0), { scale = 0.55, collide = true, light = true, line = rgb(110, 214, 82), dark = rgb(46, 120, 40) })
				kitText(m, "Panel", Enum.NormalId.Back, "NEXT: " .. T.area[state.area + 1].name, rgb(255, 245, 210))
			end
		end
	end

	---------------------------------------------------------------------------
	-- Zusatz-Parks (21.12.2026): Thema bekommt die Helfer und liefert eigene Bau-Funktionen
	---------------------------------------------------------------------------

	--- Pixel-Modell der Zusatz-Parks; am Handy die einfache Fassung. o = { stretch, collide (ein Block), solid, shadow }.
	local function themed(p: Instance, name: string, cf: CFrame, scale: number, o: any?): Model
		local m, n = ParkPixel.place(if lite or (o and o.simple) then name .. "_Handy" else name, cf, scale, p, {
			shadow = if lite then nil else ((o and o.shadow) or 6),
			solid = if o and (o.collide or o.soft) then nil else ((o and o.solid) or 12),
			collide = o and o.collide,
			stretch = o and o.stretch,
		})
		built += n
		breathe()
		return m
	end
	--- Modell aus ReplicatedStorage.ParkModels (Bäume, Statuen, Korallen …). Pivot = Fuss. nil, wenn es fehlt.
	local function mesh(p: Instance, name: string, cf: CFrame, scale: number, solid: boolean?): Model?
		local src = parkModel(name)
		if src == nil then
			return nil
		end
		local m = src:Clone()
		for _, bp in m:GetDescendants() do
			if bp:IsA("BasePart") then
				bp.Anchored = true
				bp.CanCollide = solid == true
				bp.CanQuery = false
				bp.CanTouch = false
				bp.CastShadow = not lite
				built += 1
			end
		end
		m:ScaleTo(m:GetScale() * scale)
		m:PivotTo(cf)
		m.Parent = p
		breathe()
		return m
	end
	--- Bewegt ein ganzes Modell: fn(Sekunden) -> CFrame des Pivots. Läuft gebündelt in step, nur wenn die Kamera es sieht.
	local function mover(m: Model, at: CFrame, radius: number, fn: (number) -> CFrame)
		local parts, offs = {}, {}
		for _, bp in m:GetDescendants() do
			if bp:IsA("BasePart") then
				table.insert(parts, bp)
				table.insert(offs, at:ToObjectSpace(bp.CFrame))
			end
		end
		if #parts > 0 then
			table.insert(anim.movers, { part = parts[1], parts = parts, offs = offs, radius = radius, fn = fn })
		end
	end
	if themeModule then
		local ok, made = pcall(themeModule.tycoon, {
			stageName = function(line: string, n: number): string
				return ParkThemes.stageName(ParkThemes.of(plotIndex), line, n, (T :: any)[line][n].name)
			end,
			lite = lite, isMine = isMine, base = base, G = G, WL = WL, BW = BW, BL = BL, T = T, C = C, GATE = GATE, anim = anim, half = ParkConfig.size / 2,
			W = W, WP = WP, part = part, ball = ball, cyl = cyl, rod = rod, beam = beam, sign = sign, emitter = emitter, light = light,
			pick = pick, kit = kit, kitText = kitText, pixel = pixel, baum = baum, themed = themed, mesh = mesh, mover = mover,
			sides = sides, points = points, wallRuns = wallRuns, beacon = beacon, spot = spot, meat = meat, bush = bush, flowers = flowers, tuft = tuft,
			reeds = reeds, lilies = lilies, ripples = ripples, waterStage = waterStage, bounds = bounds,
			lakePoint = lakePoint, awayFromDock = awayFromDock, dockAngle = dockAngle, SPARKLE = SPARKLE, SMOKE = SMOKE, BUBBLE = SPARKLE,
		})
		if ok then
			theme = made
		else
			warn(`[ParkController] Park-Thema Parzelle {plotIndex}: {made}`)
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------

	local function plotModel(): Instance?
		local root = Workspace:FindFirstChild(ParkConfig.world.folderName)
		return root and root:FindFirstChild("Plot_" .. tostring(plotIndex))
	end

	--- Lässt alle Teile von g aus dem Boden wachsen (nur PC: am Handy kostet ein Tween je Teil zu viel).
	local function rise(g: Folder, center: Vector3?)
		if lite then
			return
		end
		local info = TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		for _, bp in g:GetDescendants() do
			if not bp:IsA("BasePart") then
				continue
			end
			local goal = bp.CFrame
			local delay = if center then math.min(1.2, (bp.Position - center).Magnitude / 120) else 0
			bp.CFrame = goal - Vector3.new(0, 7, 0)
			task.delay(delay, function()
				if bp.Parent then
					TweenService:Create(bp, info, { CFrame = goal }):Play()
				end
			end)
		end
	end

	--- Funken-Wolke beim Kauf.
	local function puffAt(center: Vector3)
		local puff = part(folder, Vector3.new(1, 1, 1), CFrame.new(center), C.foam, M.SmoothPlastic, { transparency = 1 })
		local e = emitter(puff, {
			Texture = SPARKLE, Rate = 0, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(10, 26),
			SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(1.2, 0), LightEmission = 1,
			Color = ColorSequence.new(rgb(255, 240, 150), rgb(150, 255, 160)), Acceleration = Vector3.new(0, -14, 0),
		})
		e:Emit(if lite then 25 else 70)
		task.delay(3, function()
			puff:Destroy()
		end)
	end

	--- Räumt Animations-Einträge zu gelöschten Teilen weg.
	local function cleanAnim()
		for _, list in anim do
			for i = #list, 1, -1 do
				local e = list[i]
				local bp = e.part or (e.model and e.model[1])
				if typeof(bp) == "Instance" and bp.Parent == nil then
					table.remove(list, i)
				end
			end
		end
	end

	--- Löscht eine Gruppe über mehrere Bilder verteilt.
	local function clearGroup(g: Folder)
		for i, child in g:GetChildren() do
			child:Destroy()
			if i % 12 == 0 then
				breathe()
			end
		end
		g:Destroy()
	end

	-- Bau-Aufträge laufen einer nach dem anderen, damit das Zeitbudget je Bild für alle zusammen gilt
	local jobs: { { name: string, fn: () -> () } } = {}
	local working = false
	local function enqueue(name: string, fn: () -> ())
		table.insert(jobs, { name = name, fn = fn })
		if working then
			return
		end
		working = true
		task.spawn(function()
			slice = os.clock()
			while alive and #jobs > 0 do
				local job = table.remove(jobs, 1) :: any
				local ok, err = pcall(job.fn)
				if not ok and alive then
					warn(`[ParkController] Ausbau {job.name} Park {plotIndex}: {err}`)
				end
			end
			working = false
			budget = if lite then 0.004 else 0.007
		end)
	end

	local function rebuild(name: string, k: string, animateIn: boolean, center: Vector3?, fn: (Folder) -> ())
		if keys[name] == k then
			return
		end
		keys[name] = k
		local token = (tokens[name] or 0) + 1
		tokens[name] = token
		enqueue(name, function()
			if tokens[name] ~= token then
				return
			end
			local g = Instance.new("Folder")
			g.Name = name
			local ok, err = pcall(fn, g)
			if not alive then
				g:Destroy()
				return
			end
			if not ok then
				warn(`[ParkController] Ausbau {name} Park {plotIndex}: {err}`)
			end
			if tokens[name] ~= token then
				g:Destroy()
				return
			end
			local old = groups[name]
			if lite then
				-- Handy: alte Teile weg und neue Stück für Stück einhängen (sieht aus wie gebaut, kein Hänger)
				if old then
					clearGroup(old)
				end
				local target = Instance.new("Folder")
				target.Name = name
				target.Parent = folder
				groups[name] = target
				for i, child in g:GetChildren() do
					child.Parent = target
					if i % 12 == 0 then
						breathe()
					end
				end
				g:Destroy()
			else
				if old then
					old:Destroy()
				end
				groups[name] = g
				if animateIn then
					rise(g, center)
				end
				g.Parent = folder
			end
			cleanAnim()
			if animateIn and center then
				puffAt(center)
			end
		end)
	end

	--- Pflanzen und kleine Seen: jedes Stück hat seinen eigenen Ordner und eine Signatur ("" = weg, "n" = normal,
	--- "s" = verschneit). Neu gebaut wird nur, was seine Signatur ändert.
	local decorFolder: Folder? = nil
	local decorItems: { [string]: { sig: string, folder: Folder } } = {}
	local function rebuildDecor(state: any, wz: any, iz: any, grow: boolean, center: Vector3)
		local winter = SnowPark.active() -- Weihnachts-Event: alle Pflanzen verschneit
		local k = `{state.area}/{state.water}/{state.ice}/{state.rock}/{winter}`
		if keys.Decor == k then
			return
		end
		keys.Decor = k
		local token = (tokens.Decor or 0) + 1
		tokens.Decor = token
		enqueue("Decor", function()
			local root = decorFolder
			if root == nil then
				root = Instance.new("Folder")
				root.Name = "Decor"
				root.Parent = folder
				decorFolder = root
				Tycoon.decorFolders[plotIndex] = root
			end
			local function set(id: string, sig: string, build: (Folder) -> ())
				local item = decorItems[id]
				if (if item then item.sig else "") == sig then
					return
				end
				if item then
					decorItems[id] = nil
					item.folder:Destroy()
				end
				if sig ~= "" then
					local g = Instance.new("Folder")
					g.Name = id
					build(g)
					decorItems[id] = { sig = sig, folder = g }
					if grow then
						rise(g, center)
					end
					g.Parent = root
				end
				breathe()
			end
			for i, d in T.getDecor() do
				if tokens.Decor ~= token then
					return -- inzwischen gab es den nächsten Kauf, dessen Auftrag macht weiter
				end
				if lite and (d.kind == "flowers" or d.kind == "tuft" or (d.kind == "bush" and i % 2 == 0)) then
					continue
				end
				local sig = ""
				local rockStage = state.rock or 0
				local stoneKind = d.kind == "formation" or d.kind == "arch"
				if T.decorShown(state, d) and not T.inWaterBox(wz, d.x, d.z, 3) then
					if T.inIce(iz, d.x, d.z, 2) then
						local nearLake = iz.lakeR > 0 and (d.x - iz.lakeX) ^ 2 + (d.z - iz.lakeZ) ^ 2 < (iz.lakeR + 5) ^ 2
						local nearCave = state.ice >= 3 and (d.x - iz.caveX) ^ 2 + (d.z - iz.caveZ) ^ 2 < (12 + state.ice * 4) ^ 2
						if not nearLake and not nearCave and d.kind ~= "flowers" then
							sig = "s"
						end
					elseif winter then
						sig = if d.kind == "flowers" then "" else "s"
					else
						sig = "n"
					end
					if sig ~= "" and stoneKind then
						sig ..= tostring(rockStage) -- Steingarten wird mit jeder Stein-Stufe schöner
					end
				end
				set("P" .. i, sig, function(g)
					local snowy = sig:sub(1, 1) == "s"
					if theme then
						theme.decor(g, d, snowy, rockStage)
					elseif not snowy then
						decorBuild[d.kind](g, d, false, rockStage)
					elseif d.kind == "tree" then
						if not treeModel(g, d, true) then
							snowPine(g, d.x, d.z, d.size, d.yaw)
						end
					elseif d.kind == "pine" then
						if not pineModel(g, d, true) then
							snowPine(g, d.x, d.z, d.size, d.yaw)
						end
					elseif d.kind == "meat" then
						decorBuild.meat(g, d)
					elseif d.kind == "bush" then
						snowBush(g, d.x, d.z, d.size)
					elseif d.kind == "tuft" then
						pixel(g, "Gras_Schnee", spot(d, -0.1), 0.85 * d.size)
					elseif stoneKind then
						decorBuild[d.kind](g, d, true, rockStage)
					else
						rock(g, d, true)
					end
				end)
			end
			for i, l in T.getLakes() do
				local lsig = if not T.lakeVisible(state, l) then "" elseif T.lakeFrozen(state, l) then "f" else "n"
				set("See" .. i, lsig, function(g)
					(if theme then theme.lake else lakeDecor)(g, l, lsig == "f")
				end)
			end
			cleanAnim()
			if grow then
				puffAt(center)
			end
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
		rebuild("Fence", `{state.area}/{state.fence}`, animateIn, WP(0, 1, z1), function(g)
			if state.fence > 0 then
				(if theme then theme.fence else fenceBuild)[state.fence](g, x0 + 1, x1 - 1, z0 + 1, z1)
				pruneLake(g)
			end
		end)
		rebuild("BigLake", "1", false, nil, function(g)
			bigLake(g)
			if theme then
				theme.bigLake(g)
			end
		end)
		rebuild("Water", `{state.area}/{state.water}`, animateIn, if wz then WP(wz.x, 1, wz.z) else nil, function(g)
			if wz then
				(if theme then theme.water else waterStage)(g, state.water, wz, state)
			end
		end)
		rebuild("Ice", `{state.area}/{state.ice}`, animateIn, if iz then WP((iz.x0 + iz.x1) / 2, 1, (iz.z0 + iz.z1) / 2) else nil, function(g)
			if iz then
				stateArea = state.area;
				(if theme then theme.ice else iceStage)(g, state.ice, iz, state)
			end
		end)
		rebuild("Bounds", tostring(state.area), false, nil, function(g)
			(if theme then theme.bounds else bounds)(g, state)
			pruneLake(g)
		end)
		if theme then
			rebuild("Extras", tostring(state.area), false, nil, function(g)
				theme.extras(g, state)
			end)
			rebuild("Life", "1", false, nil, theme.life)
		end
		rebuildDecor(state, wz, iz, animateIn and areaChanged, areaCenter)
	end

	local conns: { RBXScriptConnection } = {}
	local watched: Instance? = nil
	local pollTimer = 0
	local wasWinter = SnowPark.active()
	local function watch()
		local model = plotModel()
		if model == watched then
			if wasWinter ~= SnowPark.active() then
				wasWinter = SnowPark.active()
				update()
			end
			return
		end
		wasWinter = SnowPark.active()
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		watched = model
		if model then
			for _, a in { "Tycoon_area", "Tycoon_fence", "Tycoon_water", "Tycoon_ice", "Tycoon_rock" } do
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
		if lite then
			-- 19.12.2026: am Handy Deko (Schaum, Schollen, Wasserfall) mit 30 statt 60 Schritten je Sekunde
			stepAcc += dt
			if stepAcc < 1 / 31 then
				return
			end
			dt = stepAcc
			stepAcc = 0
		end
		clock += dt
		-- Flackern der Drähte und Funken nur am PC. 21.12.2026: je Bild werden nur die wenigen angefasst, die gerade
		-- flackern (vorher alle), gleich viel Flackern wie bisher.
		if not lite and #anim.wires > 0 then
			for i = #dimmed, 1, -1 do
				local w = dimmed[i]
				if clock >= w.dim then
					w.dim = 0
					w.part.Transparency = 0
					dimmed[i] = dimmed[#dimmed]
					dimmed[#dimmed] = nil
				end
			end
			for _ = 1, math.floor(#anim.wires * math.min(dt, 0.1) * 0.5 + math.random()) do
				local w = anim.wires[math.random(#anim.wires)]
				if w.dim == 0 and w.part.Parent then
					w.dim = clock + 0.04 + math.random() * 0.1
					w.part.Transparency = 0.5
					table.insert(dimmed, w)
				end
			end
		end
		-- 21.12.2026: nur bewegen, was die Kamera sieht, und alle Teile in einem Schritt verschieben.
		-- Die Uhr läuft weiter, darum springt nichts, wenn man sich umdreht.
		local camera = workspace.CurrentCamera
		local eye, look, right, up, tanH, tanV, edgeH, edgeV
		if camera then
			local cf, view = camera.CFrame, camera.ViewportSize
			eye, look, right, up = cf.Position, cf.LookVector, cf.RightVector, cf.UpVector
			tanV = math.tan(math.rad(camera.FieldOfView) / 2)
			tanH = tanV * (if view.Y > 0 then view.X / view.Y else 1)
			edgeH, edgeV = math.sqrt(1 + tanH * tanH), math.sqrt(1 + tanV * tanV)
		end
		-- wie ViewCull.isVisible, aber mit einmal berechnetem Sichtkegel; far = weiter weg ist die Bewegung kleiner als ein Bildpunkt
		local function seen(pos: Vector3, radius: number, far: number): boolean
			if not camera then
				return true
			end
			local rel = pos - eye
			local depth = rel:Dot(look)
			return depth > -radius and depth < far
				and math.abs(rel:Dot(right)) - depth * tanH <= radius * edgeH
				and math.abs(rel:Dot(up)) - depth * tanV <= radius * edgeV
		end
		local count = 0
		local function move(p: BasePart, cf: CFrame)
			count += 1
			moveParts[count] = p
			moveFrames[count] = cf
		end
		for _, b in anim.beacons do
			if b.part.Parent and seen(b.part.Position, 6, 600) then
				move(b.part, CFrame.new(b.part.Position) * CFrame.Angles(0, clock * 4 + b.phase, 0))
			end
		end
		for _, f in anim.floes do
			if f.part and f.part.Parent and seen(f.base.Position, 12, 500) then
				local bob = CFrame.new(0, math.sin(clock * 1.4 + f.phase) * 0.18, 0) * CFrame.Angles(math.sin(clock * 0.9 + f.phase) * 0.03, math.sin(clock * 0.2 + f.phase) * 0.05, math.cos(clock * 1.1 + f.phase) * 0.03)
				move(f.part, f.base * bob * CFrame.Angles(0, 0, math.rad(90)))
				local top = f.model[2]
				if top and top.Parent then
					move(top, f.base * bob * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90)))
				end
			end
		end
		for _, a in anim.aurora do
			if a.part.Parent and seen(a.base.Position, a.part.Size.Magnitude, 1e5) then
				move(a.part, a.base * CFrame.new(0, math.sin(clock * 0.6 + a.phase) * 1.5, math.sin(clock * 0.4 + a.phase) * 2))
				a.part.Transparency = 0.62 + 0.18 * math.sin(clock * 0.8 + a.phase * 1.3)
			end
		end
		for _, s in anim.streaks do
			if s.part.Parent then
				s.y -= s.speed * dt
				if s.y < WL then
					s.y += s.top - WL
				end
				local cf = s.cf + Vector3.new(0, s.y, 0)
				if seen(cf.Position, 6, 700) then
					move(s.part, cf)
				end
			end
		end
		for _, f in anim.foam do
			if f.part.Parent and seen(f.base.Position, f.part.Size.Magnitude, if f.pulse then 500 else 350) then
				if f.pulse then
					move(f.part, f.base * CFrame.new(0, 0.05 * math.sin(clock * 3 + f.phase), 0))
					f.part.Transparency = 0.3 + 0.2 * (0.5 + 0.5 * math.sin(clock * 4 + f.phase))
				else
					move(f.part, f.base * CFrame.new(math.sin(clock * 0.7 + f.phase) * 0.4, 0, 0))
				end
			end
		end
		for _, m in anim.movers do
			if m.part.Parent and seen(m.part.Position, m.radius, 900) then
				local cf = m.fn(clock)
				for i, bp in m.parts do
					move(bp, cf * m.offs[i])
				end
			elseif m.part.Parent and (m.skip or 0) < clock then
				-- ausser Sicht: nur das erste Teil alle halbe Sekunde mitführen, damit die Sichtprüfung stimmt
				m.skip = clock + 0.5
				move(m.part, m.fn(clock) * m.offs[1])
			end
		end
		for i = #moveParts, count + 1, -1 do
			moveParts[i] = nil
			moveFrames[i] = nil
		end
		if count > 0 then
			workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	function self.destroy()
		alive = false
		for _, c in conns do
			c:Disconnect()
		end
		if Tycoon.decorFolders[plotIndex] == decorFolder then
			Tycoon.decorFolders[plotIndex] = nil
		end
		folder:Destroy()
	end

	return self
end

return Tycoon
