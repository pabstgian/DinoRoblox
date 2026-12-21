--!strict
--[[
	ArenaTVController – Live-Fernseher am Kampf-Terminal der Lobby (Wunsch des Nutzers 13.12.2026).

	Der Server (MapService, LobbyDetail/Stations.battleTerminal) baut den Bildschirm "Display" mit Ersatz-Schild und
	dem CollectionService-Tag "ArenaLiveTV". Hier legt der Client darauf eine SurfaceGui (in PlayerGui, Adornee =
	Bildschirm) mit einem ViewportFrame.

	Bild: die ECHTE Kampfarena des Zeitalters (MapNeu/<Zeitalter>/Arena, direkt hinter dem Terminal). Beim ersten
	Hinschauen kopiert der Client die Teile der Arena, die im Kamerabild liegen (Kegel um die Blickrichtung), in den
	ViewportFrame; Kleinkram in der Ferne, Lichter, Partikel und Tags fallen weg. Die Kamera steht erhöht auf der
	Lobby-Seite und filmt mit Zoom in Richtung Arena-Mitte (wie eine Sende-Kamera von weitem). Fehlt die Arena,
	steht eine kleine Ersatz-Arena da.

	Kämpfer: zufällig aus Legendär, Mythisch, Geheim, Hybriden und Fantasy-Dinos (nur Land-Baupläne), mit
	zufälliger Variante (Gold, Shiny, Shadow, Neon, Galaxy, Rainbow oder normal) und passender Grösse.
	Ablauf einer Runde: Einlauf und Brüllen, aufeinander zulaufen, abwechselnd angreifen (Treffer-Blitz,
	Schadenszahl, Lebensbalken), einer fällt, Sieger jubelt, Schnitt, nächste Runde. Endlos.

	Darüber eine Sende-Optik: rote "● LIVE"-Plakette, Lebensbalken mit Namen, Lauftext unten, Sieger-Einblendung.

	Leistung: Die Runde läuft nur, wenn der Spieler näher als `S.activeDistance` ist und die Vorderseite des
	Bildschirms im Bild hat (Prüfung alle `S.checkInterval` s). Sonst nach `S.idleStopAfter` s: Runde abbrechen,
	Modelle zerstören, Render-Verbindung trennen. Die Arena-Kopie wird erst beim ersten Hinschauen gebaut
	(in Häppchen) und bleibt danach stehen. Dino-Posen rechnen mit `S.animInterval` (30 fps).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArenaTVController = {}

---------------------------------------------------------------------------
-- Einstellungen
---------------------------------------------------------------------------

local S = {
	tag = "ArenaLiveTV",
	--- Pixel pro Stud der Bildschirm-Gui (Bildschirm 10 × 5.6 Studs → 500 × 280).
	pixelsPerStud = 50,
	--- Nur animieren, wenn der Spieler so nah ist (Studs) und den Bildschirm von vorne sieht.
	activeDistance = 110,
	checkInterval = 0.5,
	idleStopAfter = 2,
	--- Gui ab dieser Kamera-Distanz nicht mehr zeichnen.
	maxDistance = 160,
	--- Neuberechnung der Dino-Posen (Sekunden).
	animInterval = 1 / 30,
	--- Regenbogen-Farbwechsel (Sekunden zwischen zwei Schritten).
	rainbowInterval = 1 / 15,

	--- Echte Arena: Ordner MapNeu/<Zeitalter>/<arenaFolder>, Mitte = Marker/ArenaCenter.
	arenaFolder = "Arena",
	skipFolders = { Marker = true },
	--- Kopie: nur Teile im Kegel (Grad) um die Blickrichtung; kleine Teile weiter weg als smallFar fallen weg.
	cullAngle = 46,
	smallSize = 2.5,
	smallFar = 160,
	--- Teile auf der Lobby-Seite (weiter als nearCut Studs von der Mitte Richtung Kamera) verdecken die Kamera:
	--- weglassen, ausser den Ordnern in keepNear.
	nearCut = 105,
	keepNear = { Floor = true },
	--- Teile pro Frame beim Kopieren.
	cloneBatch = 150,
	--- Kinder, die an den Kopien bleiben (alles andere wird entfernt).
	keepChildren = { Texture = true, Decal = true, SpecialMesh = true, SurfaceAppearance = true },

	--- Kämpfer-Pool: Seltenheiten (nil = Fantasy-Dino ohne Seltenheit) und ausgeschlossene Baupläne.
	rarities = { Legendary = 1.0, Mythic = 1.15, Secret = 1.35 },
	fantasyFactor = 1.25,
	excludePlans = { MarineReptile = true, Avian = true, Pterosaur = true },
	--- Länge der Kämpfer in Studs: baseLength × Seltenheits-Faktor × (Eigenlänge/10)^lengthExponent, begrenzt.
	--- 13.12.2026 (Wunsch des Nutzers): rund 5-mal so gross wie zuerst (16 / 12–34), damit es krasser aussieht.
	baseLength = 80,
	lengthExponent = 0.35,
	minLength = 55,
	maxLength = 120,
	--- Varianten: Chance auf "normal", sonst gleich verteilt.
	plainChance = 0.2,
	variants = { "Gold", "Diamond", "Shadow", "Neon", "Galaxy", "Rainbow" },
	variantColors = {
		Gold = Color3.fromRGB(255, 200, 60),
		Diamond = Color3.fromRGB(140, 235, 255),
		Shadow = Color3.fromRGB(170, 90, 255),
		Neon = Color3.fromRGB(90, 255, 140),
		Galaxy = Color3.fromRGB(150, 120, 255),
		Rainbow = Color3.fromRGB(255, 120, 200),
	},

	--- Ersatz-Arena (falls die echte fehlt)
	floorRadius = 75,
	sand = Color3.fromRGB(222, 192, 140),
	sandDark = Color3.fromRGB(196, 160, 108),
	wall = Color3.fromRGB(122, 110, 98),
	wallTop = Color3.fromRGB(150, 138, 122),
	skyTop = Color3.fromRGB(96, 170, 230),
	skyBottom = Color3.fromRGB(198, 228, 246),

	--- Kamera: von der Lobby-Seite erhöht auf die Mitte, schwenkt langsam, zoomt im Kampf heran (Sichtfeld).
	camBack = 260,
	camHeight = 75,
	camLookHeight = 28,
	fovWide = 40,
	fovFight = 31,
	fovWin = 26,
	camSwayAngle = math.rad(8),
	camSwaySpeed = 0.07,

	--- Kampf
	hp = 100,
	damageMin = 12,
	damageMax = 26,
	critChance = 0.22,
	critFactor = 1.6,
	walkSeconds = 3.2,
	startOffset = 55,
	attackPause = 0.35,
	maxExchanges = 14,

	--- Farben (Theme: Blau/Grün/Amber/Rot, Kampf-Orange)
	battle = Color3.fromRGB(255, 138, 61),
	red = Color3.fromRGB(235, 64, 64),
	green = Color3.fromRGB(88, 204, 112),
	amber = Color3.fromRGB(255, 190, 60),
	white = Color3.new(1, 1, 1),
	dark = Color3.fromRGB(18, 22, 30),

	ticker = {
		"LIVE FROM THE BATTLE ARENA",
		"{a} vs {b} · Battle in progress",
		"Build a team of 3 dinos and join the fight at the terminal!",
		"Trainers are waiting in the arena · Wins bring rewards",
	},
	tickerSpeed = 60, -- Pixel pro Sekunde
}

---------------------------------------------------------------------------
-- Module (lazy, ohne harte Abhängigkeit)
---------------------------------------------------------------------------

local Shared = ReplicatedStorage:WaitForChild("Shared")

local function tryRequire(inst: Instance?): any
	if inst and inst:IsA("ModuleScript") then
		local ok, result = pcall(require, inst)
		if ok then
			return result
		end
		warn(`[ArenaTV] {inst:GetFullName()} konnte nicht geladen werden: {result}`)
	end
	return nil
end

local DinoBuilder: any = nil
local Animations: any = nil
local ModelData: any = nil
local Attacks: any = nil
local VariantLook: any = nil
local DinosConfig: any = nil
local HybridsConfig: any = nil
local VariantsConfig: any = nil

local function loadModules(): boolean
	if DinoBuilder and Animations and ModelData then
		return true
	end
	local modules = Shared:FindFirstChild("Modules")
	local anims = Shared:FindFirstChild("Animations")
	local config = Shared:FindFirstChild("Config")
	DinoBuilder = DinoBuilder or tryRequire(modules and modules:FindFirstChild("DinoBuilder"))
	VariantLook = VariantLook or tryRequire(modules and modules:FindFirstChild("VariantLook"))
	Animations = Animations or tryRequire(anims)
	Attacks = Attacks or tryRequire(anims and anims:FindFirstChild("Attacks"))
	ModelData = ModelData or tryRequire(Shared:FindFirstChild("ModelData"))
	DinosConfig = DinosConfig or tryRequire(config and config:FindFirstChild("Dinos"))
	HybridsConfig = HybridsConfig or tryRequire(config and config:FindFirstChild("Hybrids"))
	VariantsConfig = VariantsConfig or tryRequire(config and config:FindFirstChild("Variants"))
	return DinoBuilder ~= nil and Animations ~= nil and ModelData ~= nil
end

local function displayName(id: string): string
	for _, cfg in { DinosConfig, HybridsConfig } do
		local entry = cfg and cfg.get and cfg.get(id)
		if entry and entry.displayName then
			return entry.displayName
		end
	end
	-- Fantasy-IDs wie "FeuerRaptor" lesbar machen
	return (id:gsub("(%l)(%u)", "%1 %2"))
end

local function variantName(variantId: string): string
	local entry = VariantsConfig and VariantsConfig.get and VariantsConfig.get(variantId)
	if entry and entry.displayName then
		return entry.displayName
	end
	return variantId
end

local function rarityOf(id: string): string?
	if Attacks and Attacks.rarity then
		local ok, r = pcall(Attacks.rarity, id)
		if ok then
			return r
		end
	end
	return nil
end

--- Pool der "krassen" Kämpfer: id → Grössen-Faktor. Einmal berechnet.
local pool: { string }? = nil
local poolFactor: { [string]: number } = {}

local function fighterPool(): { string }
	if pool then
		return pool
	end
	local list = {}
	for _, id in ModelData.list() do
		local def = ModelData.get(id)
		if def and not S.excludePlans[def.bodyPlan] then
			local r = rarityOf(id)
			local factor = if r == nil then S.fantasyFactor else S.rarities[r]
			if factor then
				table.insert(list, id)
				poolFactor[id] = factor
			end
		end
	end
	pool = list
	return list
end

---------------------------------------------------------------------------
-- Kleine Helfer
---------------------------------------------------------------------------

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for key, value in props do
		(inst :: any)[key] = value
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent: Instance, px: number)
	new("UICorner", { CornerRadius = UDim.new(0, px) }, parent)
end

local function stroke(parent: Instance, px: number, color: Color3?)
	new("UIStroke", { Thickness = px, Color = color or S.dark, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		TextColor3 = S.white,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
	}
	for k, v in props do
		base[k] = v
	end
	return new("TextLabel", base, parent)
end

local function block(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	return new("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
		Shape = shape or Enum.PartType.Block,
		CFrame = cf,
		Size = size,
		Color = color,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

---------------------------------------------------------------------------
-- Fernseher (eine Instanz pro getaggtem Bildschirm)
---------------------------------------------------------------------------

type Fighter = {
	id: string,
	name: string,
	variant: string,
	model: Model,
	hp: number,
	side: number, -- -1 links, +1 rechts (im Bild)
	home: CFrame,
	height: number,
	length: number,
}

type TV = {
	part: BasePart,
	gui: SurfaceGui,
	viewport: ViewportFrame,
	world: WorldModel,
	scenery: Folder,
	camera: Camera,
	overlay: Frame,
	fx: Folder,
	bars: { [number]: { fill: Frame, name: TextLabel, hp: TextLabel } },
	tickerText: TextLabel,
	tickerClip: Frame,
	tickerIndex: number,
	liveDot: TextLabel,
	banner: Frame,
	bannerTitle: TextLabel,
	bannerSub: TextLabel,
	fade: Frame,
	fighters: { Fighter },
	running: boolean,
	thread: thread?,
	token: number,
	render: RBXScriptConnection?,
	fov: number,
	fovGoal: number,
	clock: number,
	rainbowClock: number,
	lastSeen: number,
	lastPair: { string },
	pair: { string },
	arenaBuilt: boolean,
	--- Arena-Lage: Bodenpunkt der Mitte, Richtung zur Kamera (waagrecht), Bild-Rechts
	center: Vector3,
	back: Vector3,
	right: Vector3,
}

local tvs: { [BasePart]: TV } = {}

--- Arena-Ordner des Zeitalters, zu dem der Bildschirm gehört (Vorfahre direkt unter MapNeu o. ä.).
local function findArena(part: BasePart): Instance?
	local node: Instance? = part.Parent
	while node and node ~= Workspace do
		local arena = node:FindFirstChild(S.arenaFolder)
		if arena and arena ~= part and (arena:IsA("Folder") or arena:IsA("Model")) and arena:FindFirstChild("Marker") then
			return arena
		end
		node = node.Parent
	end
	return nil
end

local function cameraBase(tv: TV, angle: number): CFrame
	local back = tv.back
	local rotated = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(back)
	local pos = tv.center + rotated * S.camBack + Vector3.new(0, S.camHeight, 0)
	return CFrame.lookAt(pos, tv.center + Vector3.new(0, S.camLookHeight, 0))
end

local function project(tv: TV, worldPos: Vector3): UDim2?
	local cam = tv.camera
	local rel = cam.CFrame:PointToObjectSpace(worldPos)
	if rel.Z > -0.1 then
		return nil
	end
	local size = tv.viewport.AbsoluteSize
	local aspect = if size.Y > 0 then size.X / size.Y else 16 / 9
	local tanY = math.tan(math.rad(cam.FieldOfView) / 2)
	local nx = rel.X / (-rel.Z * tanY * aspect)
	local ny = rel.Y / (-rel.Z * tanY)
	return UDim2.fromScale((nx + 1) / 2, (1 - ny) / 2)
end

--- Lage der Arena bestimmen (ohne zu kopieren). Ersatz: Ursprung, Kamera auf -Z.
local function locateArena(tv: TV)
	local arena = findArena(tv.part)
	local marker = arena and arena:FindFirstChild("Marker")
	local centerPart = marker and marker:FindFirstChild("ArenaCenter")
	if centerPart and centerPart:IsA("BasePart") then
		local c = centerPart.Position
		local toTv = tv.part.Position - c
		toTv = Vector3.new(toTv.X, 0, toTv.Z)
		tv.back = if toTv.Magnitude > 1 then toTv.Unit else Vector3.new(0, 0, -1)
		-- Boden unter der Mitte
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { arena :: Instance }
		local hit = Workspace:Raycast(c + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
		tv.center = if hit then hit.Position else c
	else
		tv.center = Vector3.zero
		tv.back = Vector3.new(0, 0, -1)
	end
	tv.right = (-tv.back):Cross(Vector3.yAxis).Unit
end

--- Ersatz-Arena (rund, wenige Teile) um tv.center.
local function buildFallbackArena(tv: TV)
	local world = tv.scenery
	local o = tv.center
	local R = S.floorRadius
	local flat = CFrame.Angles(0, 0, math.rad(90))
	block(world, "Floor", CFrame.new(o + Vector3.new(0, -0.5, 0)) * flat, Vector3.new(1, R * 2, R * 2), S.sand, Enum.PartType.Cylinder)
	block(world, "Ring", CFrame.new(o + Vector3.new(0, -0.46, 0)) * flat, Vector3.new(1, 50, 50), S.sandDark, Enum.PartType.Cylinder)
	block(world, "Center", CFrame.new(o + Vector3.new(0, -0.42, 0)) * flat, Vector3.new(1, 45, 45), S.sand, Enum.PartType.Cylinder)
	local rng = Random.new(7)
	local segments = 28
	for i = 0, segments - 1 do
		local a = (i + 0.5) / segments * math.pi * 2
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local width = 2 * math.pi * R / segments + 0.8
		local look = CFrame.lookAt(o + dir * R, o)
		block(world, "Wall", look * CFrame.new(0, 5, 0), Vector3.new(width, 10, 3), S.wall)
		block(world, "WallTop", look * CFrame.new(0, 10.4, 0), Vector3.new(width, 0.8, 4), S.wallTop)
		for k = -2, 2 do
			block(world, "Fan", look * CFrame.new(k * 3, 12, 2), Vector3.new(1.6, 2, 1.6), Color3.fromHSV(rng:NextNumber(), 0.55, 0.85))
		end
	end
end

--- Kopiert die sichtbaren Teile der echten Arena in den ViewportFrame (in Häppchen, nur einmal).
local function buildArenaCopy(tv: TV, alive: () -> boolean)
	local arena = findArena(tv.part)
	if not arena then
		buildFallbackArena(tv)
		return
	end
	local cam = cameraBase(tv, 0)
	local camPos, look = cam.Position, cam.LookVector
	local cone = math.rad(S.cullAngle)
	local count = 0
	local queue: { BasePart } = {}
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local top: Instance = d
			while top.Parent and top.Parent ~= arena do
				top = top.Parent
			end
			local along = (d.Position - tv.center):Dot(tv.back)
			local near = along > S.nearCut and not S.keepNear[top.Name]
			if not S.skipFolders[top.Name] and not near then
				local v = d.Position - camPos
				local dist = v.Magnitude
				local radius = d.Size.Magnitude / 2
				local small = math.max(d.Size.X, d.Size.Y, d.Size.Z) < S.smallSize and dist > S.smallFar
				if not small and dist > 0.1 and v:Dot(look) > -radius then
					local ang = math.acos(math.clamp(v.Unit:Dot(look), -1, 1))
					if ang - math.atan2(radius, dist) <= cone then
						table.insert(queue, d)
					end
				end
			end
		end
	end
	for i, src in queue do
		local copy = src:Clone()
		if copy then
			for _, child in copy:GetChildren() do
				if not S.keepChildren[child.ClassName] then
					child:Destroy()
				end
			end
			for _, tagName in CollectionService:GetTags(copy) do
				CollectionService:RemoveTag(copy, tagName)
			end
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false
			copy.CanTouch = false
			copy.CastShadow = false
			copy.Parent = tv.scenery
			count += 1
		end
		if i % S.cloneBatch == 0 then
			task.wait()
			if not alive() then
				return
			end
		end
	end
	local _ = count
end

local function buildOverlay(tv: TV)
	local overlay = tv.overlay
	-- leichte Abdunklung oben/unten (Bildschirm-Look)
	local shade = new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 1 }, overlay)
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.24, 1),
			NumberSequenceKeypoint.new(0.78, 1),
			NumberSequenceKeypoint.new(1, 0.45),
		}),
	}, shade)

	-- ● LIVE
	local live = new("Frame", { Name = "Live", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(62, 24), BackgroundColor3 = S.red, ZIndex = 5 }, overlay)
	corner(live, 6)
	stroke(live, 2)
	tv.liveDot = label(live, { Name = "Dot", Position = UDim2.fromOffset(5, 0), Size = UDim2.fromOffset(14, 24), Text = "●", TextSize = 14, ZIndex = 6 })
	label(live, { Position = UDim2.fromOffset(20, 0), Size = UDim2.fromOffset(40, 24), Text = "LIVE", Font = Enum.Font.LuckiestGuy, TextSize = 18, ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Left })

	-- Lebensbalken: links und rechts oben, "VS" in der Mitte
	tv.bars = {}
	for _, side in { -1, 1 } do
		local holder = new("Frame", {
			Name = if side < 0 then "BarLeft" else "BarRight",
			AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0),
			Position = UDim2.new(0.5, side * 20, 0, 8),
			Size = UDim2.fromOffset(160, 34),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, overlay)
		local align = if side < 0 then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
		local name = label(holder, {
			Name = "Name",
			Size = UDim2.new(1, 0, 0, 16),
			Text = "",
			TextScaled = true,
			Font = Enum.Font.LuckiestGuy,
			TextXAlignment = align,
			ZIndex = 6,
			TextStrokeTransparency = 0.3,
		})
		new("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 8 }, name)
		local back = new("Frame", { Name = "Back", Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = S.dark, ZIndex = 6 }, holder)
		corner(back, 4)
		stroke(back, 2)
		local fill = new("Frame", {
			Name = "Fill",
			AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0),
			Position = UDim2.fromScale(if side < 0 then 1 else 0, 0),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = S.green,
			ZIndex = 7,
		}, back)
		corner(fill, 4)
		local hp = label(back, { Name = "Hp", Size = UDim2.fromScale(1, 1), Text = "", TextSize = 10, ZIndex = 8, TextStrokeTransparency = 0.3 })
		tv.bars[side] = { fill = fill, name = name, hp = hp }
	end
	label(overlay, { Name = "Vs", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(40, 26), Text = "VS", Font = Enum.Font.LuckiestGuy, TextSize = 22, TextColor3 = S.amber, TextStrokeTransparency = 0, ZIndex = 6 })

	-- Lauftext unten
	local bar = new("Frame", { Name = "Ticker", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = S.dark, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 5 }, overlay)
	local tag = new("Frame", { Name = "Tag", Size = UDim2.new(0, 120, 1, 0), BackgroundColor3 = S.battle, BorderSizePixel = 0, ZIndex = 6 }, bar)
	label(tag, { Size = UDim2.fromScale(1, 1), Text = "BATTLE ARENA", Font = Enum.Font.LuckiestGuy, TextSize = 17, ZIndex = 7 })
	tv.tickerClip = new("Frame", { Name = "Clip", Position = UDim2.fromOffset(128, 0), Size = UDim2.new(1, -134, 1, 0), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 6 }, bar)
	tv.tickerText = label(tv.tickerClip, {
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Position = UDim2.fromOffset(400, 0),
		Text = S.ticker[1],
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 7,
	})
	tv.tickerIndex = 1

	-- Sieger-Einblendung
	local banner = new("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(290, 74), BackgroundColor3 = S.dark, BackgroundTransparency = 0.1, Visible = false, ZIndex = 10 }, overlay)
	corner(banner, 10)
	stroke(banner, 3, S.amber)
	new("UIScale", { Scale = 1 }, banner)
	tv.bannerTitle = label(banner, { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 36), Text = "VICTORY!", Font = Enum.Font.LuckiestGuy, TextSize = 34, TextColor3 = S.amber, ZIndex = 11 })
	tv.bannerSub = label(banner, { Position = UDim2.new(0, 8, 0, 44), Size = UDim2.new(1, -16, 0, 22), Text = "", TextScaled = true, ZIndex = 11 })
	new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 9 }, tv.bannerSub)
	tv.banner = banner

	-- Schnitt zwischen den Runden
	tv.fade = new("Frame", { Name = "Fade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, overlay)
end

local function createTV(part: BasePart): TV?
	local player = Players.LocalPlayer
	local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	if not playerGui then
		return nil
	end
	local gui = new("SurfaceGui", {
		Name = "ArenaLiveTV",
		Adornee = part,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = S.pixelsPerStud,
		LightInfluence = 0,
		Brightness = 1.2,
		MaxDistance = S.maxDistance,
		ClipsDescendants = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	-- Himmel hinter der Arena
	local sky = new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundColor3 = S.white, BorderSizePixel = 0, ZIndex = 0 }, gui)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(S.skyTop, S.skyBottom) }, sky)
	local sun = Lighting:GetSunDirection()
	local viewport = new("ViewportFrame", {
		Name = "Arena",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(160, 156, 150),
		LightColor = Color3.fromRGB(255, 246, 232),
		LightDirection = if sun.Y > 0.1 then -sun else Vector3.new(-0.6, -1, 0.4),
		ZIndex = 1,
	}, gui)
	local world = new("WorldModel", { Name = "World" }, viewport)
	local scenery = new("Folder", { Name = "Scenery" }, viewport)
	local camera = new("Camera", { Name = "TVCamera", FieldOfView = S.fovWide }, viewport)
	viewport.CurrentCamera = camera
	local overlay = new("Frame", { Name = "Overlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, gui)
	local fx = new("Folder", { Name = "Fx" }, world)

	local tv: TV = {
		part = part,
		gui = gui,
		viewport = viewport,
		world = world,
		scenery = scenery,
		camera = camera,
		overlay = overlay,
		fx = fx,
		bars = {},
		tickerText = nil :: any,
		tickerClip = nil :: any,
		tickerIndex = 1,
		liveDot = nil :: any,
		banner = nil :: any,
		bannerTitle = nil :: any,
		bannerSub = nil :: any,
		fade = nil :: any,
		fighters = {},
		running = false,
		thread = nil,
		token = 0,
		render = nil,
		fov = S.fovWide,
		fovGoal = S.fovWide,
		clock = 0,
		rainbowClock = 0,
		lastSeen = 0,
		lastPair = {},
		pair = {},
		arenaBuilt = false,
		center = Vector3.zero,
		back = Vector3.new(0, 0, -1),
		right = Vector3.xAxis,
	}
	locateArena(tv)
	buildOverlay(tv)
	tv.fade.BackgroundTransparency = 0
	camera.CFrame = cameraBase(tv, 0)
	gui.Parent = playerGui
	-- 15.12.2026 (Bildschirm flackerte): Das Ersatz-Schild kann NACH dem Tag ankommen (Karte baut in Etappen).
	-- Zwei SurfaceGuis auf derselben Fläche flackern gegeneinander, darum jedes SignGui sofort und dauerhaft aus.
	local function hideSign(child: Instance)
		if child.Name == "SignGui" and child:IsA("SurfaceGui") then
			child.Enabled = false
			child:GetPropertyChangedSignal("Enabled"):Connect(function()
				if tvs[part] ~= nil and child.Enabled then
					child.Enabled = false
				end
			end)
		end
	end
	for _, child in part:GetChildren() do
		hideSign(child)
	end
	part.ChildAdded:Connect(hideSign)
	return tv
end

---------------------------------------------------------------------------
-- Runde
---------------------------------------------------------------------------

local function clearFighters(tv: TV)
	for _, f in tv.fighters do
		pcall(Animations.stop, f.model)
		f.model:Destroy()
	end
	table.clear(tv.fighters)
	tv.fx:ClearAllChildren()
	for _, child in tv.overlay:GetChildren() do
		if child.Name == "Damage" then
			child:Destroy()
		end
	end
	tv.banner.Visible = false
end

local function fighterTitle(f: Fighter): string
	if f.variant == "None" then
		return string.upper(f.name)
	end
	return string.upper(`{variantName(f.variant)} {f.name}`)
end

local function setBar(tv: TV, f: Fighter, instant: boolean?)
	local bar = tv.bars[f.side]
	local frac = math.clamp(f.hp / S.hp, 0, 1)
	local color = if frac > 0.5 then S.green elseif frac > 0.25 then S.amber else S.red
	bar.name.Text = fighterTitle(f)
	bar.name.TextColor3 = S.variantColors[f.variant] or S.white
	bar.hp.Text = `{math.max(0, math.ceil(f.hp))} / {S.hp}`
	if instant then
		bar.fill.Size = UDim2.fromScale(frac, 1)
		bar.fill.BackgroundColor3 = color
	else
		TweenService:Create(bar.fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(frac, 1), BackgroundColor3 = color }):Play()
	end
end

local function pickVariant(rng: Random): string
	if rng:NextNumber() < S.plainChance then
		return "None"
	end
	return S.variants[rng:NextInteger(1, #S.variants)]
end

local function buildFighter(tv: TV, id: string, side: number, variant: string): Fighter?
	local def = ModelData.get(id)
	if not def then
		return nil
	end
	local native = math.max(def.size[1], def.size[3], 1)
	local factor = poolFactor[id] or 1
	local length = math.clamp(S.baseLength * factor * (native / 10) ^ S.lengthExponent, S.minLength, S.maxLength)
	local ok, model = pcall(DinoBuilder.build, id, {
		variant = variant,
		scale = length / native,
		detail = "low",
		animated = true,
		anchored = true,
		castShadow = false,
	})
	if not ok or typeof(model) ~= "Instance" then
		warn(`[ArenaTV] Modell {id} nicht gebaut: {model}`)
		return nil
	end
	-- Welt-Effekte der Variante abschalten (im ViewportFrame wirkungslos, sonst zählt sie der VariantLookController)
	pcall(function()
		CollectionService:RemoveTag(model, DinoBuilder.Settings.tag)
		if VariantLook then
			CollectionService:RemoveTag(model, VariantLook.TAG)
			VariantLook.setAura(model, false)
			local hl = model:FindFirstChild(VariantLook.HIGHLIGHT)
			if hl then
				hl:Destroy()
			end
		end
	end)
	local size = model:GetExtentsSize()
	local half = math.max(size.X, size.Z) / 2
	local right = tv.right
	local homePos = tv.center + right * side * (half + 1)
	local home = CFrame.lookAt(homePos, homePos - right * side)
	local start = home + right * side * S.startOffset
	-- leuchtender Ring unter Varianten (bewegt sich mit dem Modell)
	local ringColor = S.variantColors[variant]
	if ringColor then
		local ring = block(model, "TVVariantRing", CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.15, half * 1.7, half * 1.7), ringColor, Enum.PartType.Cylinder)
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.35
		local pivot = model:GetPivot()
		ring.CFrame = pivot * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	model:PivotTo(start)
	model.Parent = tv.world
	return {
		id = id,
		name = displayName(id),
		variant = variant,
		model = model,
		hp = S.hp,
		side = side,
		home = home,
		height = size.Y,
		length = half * 2,
	}
end

local function slide(models: { Model }, from: { CFrame }, to: { CFrame }, seconds: number, easing: ((number) -> number)?)
	local t = 0
	while t < seconds do
		t += RunService.Heartbeat:Wait()
		local a = math.clamp(t / seconds, 0, 1)
		if easing then
			a = easing(a)
		end
		for i, m in models do
			if m.Parent then
				m:PivotTo(from[i]:Lerp(to[i], a))
			end
		end
	end
end

local function easeOut(a: number): number
	return 1 - (1 - a) ^ 2
end

local function bump(a: number): number
	return math.sin(a * math.pi)
end

local function impactFx(tv: TV, target: Fighter, damage: number, crit: boolean)
	local pivot = target.model:GetPivot()
	local pos = (pivot * CFrame.new(0, target.height * 0.55, -target.length * 0.3)).Position
	local flash = block(tv.fx, "Flash", CFrame.new(pos), Vector3.one * 1, if crit then S.amber else S.white, Enum.PartType.Ball)
	flash.Material = Enum.Material.Neon
	local grow = target.height * (if crit then 0.9 else 0.6)
	TweenService:Create(flash, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = Vector3.one * grow, Transparency = 1 }):Play()
	task.delay(0.35, function()
		flash:Destroy()
	end)
	-- Schadenszahl über dem Ziel (2D über dem ViewportFrame)
	local at = project(tv, pivot.Position + Vector3.new(0, target.height * 1.05, 0))
	if at then
		local text = if crit then `-{damage}!` else `-{damage}`
		local dmg = label(tv.overlay, {
			Name = "Damage",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = at,
			Size = UDim2.fromOffset(90, 30),
			Text = text,
			Font = Enum.Font.LuckiestGuy,
			TextSize = if crit then 30 else 24,
			TextColor3 = if crit then S.amber else S.white,
			TextStrokeTransparency = 0,
			ZIndex = 9,
		})
		TweenService:Create(dmg, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = at - UDim2.fromOffset(0, 34),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
		task.delay(0.95, function()
			dmg:Destroy()
		end)
	end
	-- Rückstoss (nach hinten = lokal +Z)
	local m = target.model
	task.spawn(slide, { m }, { pivot }, { pivot * CFrame.new(0, 0, target.length * 0.08 + 0.6) }, 0.25, bump)
end

local function showBanner(tv: TV, title: string, sub: string, color: Color3?)
	tv.bannerTitle.Text = title
	tv.bannerSub.Text = sub
	tv.bannerSub.TextColor3 = color or S.white
	local scale = tv.banner:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 0.3
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	tv.banner.Visible = true
end

local function nextTicker(tv: TV)
	tv.tickerIndex = tv.tickerIndex % #S.ticker + 1
	local text = S.ticker[tv.tickerIndex]
	local a, b = tv.pair[1], tv.pair[2]
	text = text:gsub("{a}", if a then displayName(a) else "?"):gsub("{b}", if b then displayName(b) else "?")
	tv.tickerText.Text = text
	tv.tickerText.Position = UDim2.fromOffset(tv.tickerClip.AbsoluteSize.X, 0)
end

local function pickPair(tv: TV): (string?, string?)
	local list = fighterPool()
	if #list < 2 then
		return nil, nil
	end
	local rng = Random.new()
	local function pick(exclude: { string }): string
		for _ = 1, 20 do
			local id = list[rng:NextInteger(1, #list)]
			if not table.find(exclude, id) then
				return id
			end
		end
		return list[rng:NextInteger(1, #list)]
	end
	local a = pick(tv.lastPair)
	local excl = table.clone(tv.lastPair)
	table.insert(excl, a)
	local b = pick(excl)
	return a, b
end

local function fade(tv: TV, to: number, seconds: number)
	TweenService:Create(tv.fade, TweenInfo.new(seconds), { BackgroundTransparency = to }):Play()
	task.wait(seconds)
end

local function playRound(tv: TV, token: number)
	local alive = function(): boolean
		return tv.token == token
	end
	if not tv.arenaBuilt then
		-- 15.12.2026 (Arena fehlte im Bild): Die Karte baut in Etappen, die Arena kommt evtl. erst nach dem
		-- Bildschirm an. Bis 10 s auf sie warten und ihre Lage JETZT bestimmen (nicht beim Anlegen des Fernsehers).
		local waited = 0
		while findArena(tv.part) == nil and waited < 10 and alive() do
			waited += task.wait(0.5)
		end
		if not alive() then
			return
		end
		locateArena(tv)
		tv.scenery:ClearAllChildren()
		buildArenaCopy(tv, alive)
		if not alive() then
			tv.scenery:ClearAllChildren()
			return
		end
		tv.arenaBuilt = true
	end
	local idA, idB = pickPair(tv)
	if not idA or not idB then
		task.wait(2)
		return
	end
	local rng = Random.new()
	tv.lastPair = { idA, idB }
	tv.pair = { idA, idB }
	local a = buildFighter(tv, idA, -1, pickVariant(rng))
	task.wait()
	local b = buildFighter(tv, idB, 1, pickVariant(rng))
	if not a or not b then
		if a then
			table.insert(tv.fighters, a)
		end
		if b then
			table.insert(tv.fighters, b)
		end
		clearFighters(tv)
		task.wait(1)
		return
	end
	tv.fighters = { a, b }
	for _, f in tv.fighters do
		Animations.play(f.model, "Idle")
		Animations.setUpdateInterval(f.model, S.animInterval)
		setBar(tv, f, true)
	end
	tv.fovGoal = S.fovWide
	fade(tv, 1, 0.4)
	if not alive() then
		return
	end

	-- Einlauf: brüllen, dann aufeinander zulaufen
	Animations.play(a.model, "Roar")
	task.wait(0.6)
	Animations.play(b.model, "Roar")
	task.wait(1.4)
	if not alive() then
		return
	end
	local speed = S.startOffset / S.walkSeconds
	for _, f in tv.fighters do
		Animations.play(f.model, "Walk", { moveSpeed = speed })
	end
	tv.fovGoal = S.fovFight
	slide({ a.model, b.model }, { a.model:GetPivot(), b.model:GetPivot() }, { a.home, b.home }, S.walkSeconds, easeOut)
	for _, f in tv.fighters do
		Animations.play(f.model, "Idle")
	end
	task.wait(0.3)

	-- Schlagabtausch
	local attacker, target = a, b
	if rng:NextNumber() < 0.5 then
		attacker, target = b, a
	end
	for _ = 1, S.maxExchanges do
		if not alive() then
			return
		end
		local special = rng:NextNumber() < 0.3
		local clip = if special then "Special" else "Attack"
		local impact = if special then 0.9 else 0.45
		local crit = rng:NextNumber() < S.critChance
		local damage = rng:NextInteger(S.damageMin, S.damageMax)
		if special then
			damage = math.floor(damage * 1.3)
		end
		if crit then
			damage = math.floor(damage * S.critFactor)
		end
		local ok = pcall(Animations.play, attacker.model, clip, { impactTime = impact })
		if not ok then
			Animations.play(attacker.model, "Attack", { impactTime = 0.45 })
			impact = 0.45
		end
		-- Ausfallschritt nach vorne (lokal -Z)
		local cf = attacker.home
		local lunge = attacker.length * 0.12 + 1
		task.spawn(slide, { attacker.model }, { cf }, { cf * CFrame.new(0, 0, -lunge) }, impact + 0.35, bump)
		task.wait(impact)
		if not alive() then
			return
		end
		target.hp -= damage
		Animations.play(target.model, "Hit", { side = target.side })
		impactFx(tv, target, damage, crit)
		setBar(tv, target)
		task.wait(0.55 + S.attackPause)
		if target.hp <= 0 then
			break
		end
		attacker, target = target, attacker
	end
	if not alive() then
		return
	end

	-- Ende: Verlierer fällt, Sieger jubelt
	local winner, loser = attacker, target
	if loser.hp > 0 then
		-- Kampf zu lang: der mit weniger Leben verliert
		if a.hp < b.hp then
			winner, loser = b, a
		else
			winner, loser = a, b
		end
		loser.hp = 0
		setBar(tv, loser)
	end
	Animations.play(loser.model, "KO", { side = loser.side })
	task.wait(0.9)
	Animations.play(winner.model, "Victory")
	tv.fovGoal = S.fovWin
	showBanner(tv, "VICTORY!", fighterTitle(winner), S.variantColors[winner.variant])
	task.wait(3)
	if not alive() then
		return
	end
	fade(tv, 0, 0.35)
	clearFighters(tv)
	nextTicker(tv)
end

---------------------------------------------------------------------------
-- Start / Stopp je nach Sichtbarkeit
---------------------------------------------------------------------------

local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any

local function onRender(tv: any, dt: number)
	-- 20.12.2026: Handy-Modus: das Fernsehbild mit 30 statt 60 Schritten je Sekunde
	if DeviceMode.isPhone() then
		tv.skipped = (tv.skipped or 0) + dt
		if tv.skipped < 1 / 31 then
			return
		end
		dt = tv.skipped
		tv.skipped = 0
	end
	tv.clock += dt
	tv.fov += (tv.fovGoal - tv.fov) * math.min(dt * 1.5, 1)
	local angle = math.sin(tv.clock * S.camSwaySpeed * math.pi * 2) * S.camSwayAngle
	tv.camera.CFrame = cameraBase(tv, angle)
	tv.camera.FieldOfView = tv.fov
	-- Regenbogen-Varianten wechseln die Farbe
	tv.rainbowClock += dt
	if tv.rainbowClock >= S.rainbowInterval then
		tv.rainbowClock = 0
		for _, f in tv.fighters do
			if f.variant == "Rainbow" then
				pcall(DinoBuilder.setHueShift, f.model, (tv.clock * 0.2) % 1)
			end
		end
	end
	-- Lauftext
	local text = tv.tickerText
	local x = text.Position.X.Offset - S.tickerSpeed * dt
	if x < -text.AbsoluteSize.X then
		nextTicker(tv)
	else
		text.Position = UDim2.fromOffset(x, 0)
	end
	-- LIVE-Punkt blinkt
	tv.liveDot.TextTransparency = if (tv.clock % 1.2) < 0.75 then 0 else 0.8
end

local function startTV(tv: TV)
	if tv.running then
		return
	end
	tv.running = true
	tv.token += 1
	local token = tv.token
	tv.render = RunService.RenderStepped:Connect(function(dt)
		onRender(tv, dt)
	end)
	tv.fade.BackgroundTransparency = 0
	tv.thread = task.spawn(function()
		while tv.token == token do
			local ok, err = pcall(playRound, tv, token)
			if not ok then
				warn(`[ArenaTV] Runde fehlgeschlagen: {err}`)
				if tv.token == token then
					clearFighters(tv)
				end
				task.wait(2)
			end
		end
	end)
end

local function stopTV(tv: TV)
	if not tv.running then
		return
	end
	tv.running = false
	tv.token += 1
	if tv.thread and coroutine.status(tv.thread) ~= "dead" then
		pcall(task.cancel, tv.thread)
	end
	tv.thread = nil
	if tv.render then
		tv.render:Disconnect()
		tv.render = nil
	end
	clearFighters(tv)
	tv.fade.BackgroundTransparency = 0
end

local function isWatched(tv: TV): boolean
	local part = tv.part
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not camera or not root or not part:IsDescendantOf(Workspace) then
		return false
	end
	if (root.Position - part.Position).Magnitude > S.activeDistance * (if DeviceMode.isPhone() then 0.6 else 1) then
		return false
	end
	local camPos = camera.CFrame.Position
	if (camPos - part.Position):Dot(part.CFrame.LookVector) <= 0 then
		return false -- Rückseite
	end
	local _, onScreen = camera:WorldToViewportPoint(part.Position)
	if onScreen then
		return true
	end
	-- Ecken prüfen (Bildschirm halb im Bild)
	local half = part.Size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			local _, cornerOn = camera:WorldToViewportPoint((part.CFrame * CFrame.new(sx * half.X, sy * half.Y, 0)).Position)
			if cornerOn then
				return true
			end
		end
	end
	return false
end

local function removeTV(part: BasePart)
	local tv = tvs[part]
	if not tv then
		return
	end
	tvs[part] = nil
	stopTV(tv)
	tv.gui:Destroy()
	local sign = part:FindFirstChild("SignGui")
	if sign and sign:IsA("SurfaceGui") then
		sign.Enabled = true
	end
end

local function addTV(inst: Instance)
	if not inst:IsA("BasePart") or tvs[inst] then
		return
	end
	if not loadModules() then
		return -- Ersatz-Schild bleibt sichtbar
	end
	local ok, tv = pcall(createTV, inst)
	if ok and tv then
		tvs[inst] = tv
	elseif not ok then
		warn(`[ArenaTV] Fernseher nicht gebaut: {tv}`)
	end
end

function ArenaTVController:Start()
	CollectionService:GetInstanceAddedSignal(S.tag):Connect(addTV)
	CollectionService:GetInstanceRemovedSignal(S.tag):Connect(function(inst)
		if inst:IsA("BasePart") then
			removeTV(inst)
		end
	end)
	for _, inst in CollectionService:GetTagged(S.tag) do
		task.spawn(addTV, inst)
	end
	while true do
		task.wait(S.checkInterval)
		local now = os.clock()
		for _, tv in tvs do
			if isWatched(tv) then
				tv.lastSeen = now
				startTV(tv)
			elseif tv.running and now - tv.lastSeen > S.idleStopAfter then
				stopTV(tv)
			end
		end
	end
end

return ArenaTVController
