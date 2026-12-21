--!strict
--[[
	ParkController/Scenery – Kulisse eines Dino-Parks auf dem Client (13.12.2026, Wunsch des Nutzers).

	Baut aus Config/Park.luau (getLandscape, fence, front) für EINE Parzelle:
	  - Elektrozaun: Betonsockel, Stahlpfosten, Gitter, Querstreben, Isolatoren, 3 gedämpfte Stromleitungen,
	    Warnschilder "HOCHSPANNUNG"
	  - Tor: zwei Pfeiler mit Warnstreifen, Querträger mit Schild "DINO-PARK / von <Name>", zwei offene Torflügel,
	    Flutlicht und drehende Warnleuchten
	  - Vorplatz: leuchtender Ankunftskreis, Park-Terminal (mit Bildschirm), Rückkehr-Portal, Laternen
	  - Natur: Palmen, Laubbäume, Nadelbäume, Büsche, Farne, Grasbüschel, Felsen; Waldstreifen ausserhalb
	Das Gelände (Terrain) baut der Server (ParkService/Land). Höhe der Teile: Raycast aufs Terrain, sonst
	Park.groundHeight.

	Gebaut wird schrittweise (Zeitbudget je Frame, `step`), damit nichts ruckelt. Animationen (Flackern, Funken,
	Warnleuchten, Puls des Ankunftskreises, Strudel) laufen nur, solange der Spieler nah ist.

	    local scenery = Scenery.new(plotIndex, { ownerName, isMine, settings, parent, onTerminal, onReturn })
	    scenery.step(dt, focus)      -- jede Frame
	    scenery.setDisplayCount(n)   -- Anzeige auf dem Terminal-Bildschirm
	    scenery.destroy()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ParkConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Park") :: ModuleScript)
-- Park zum Ausbauen (14.12.2026): statt festem Park baut script.Parent.Tycoon Fläche, Gehege, Wasser und Eis nach Stand
local TycoonConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ParkTycoon") :: ModuleScript)
local TycoonScenery = require(script.Parent:WaitForChild("Tycoon") :: ModuleScript)
local TYC = TycoonConfig.enabled
local ParkKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ParkKit") :: ModuleScript)
local KulisseModule = require(script.Parent:WaitForChild("Kulisse") :: ModuleScript)
local ParkPixel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ParkPixel") :: ModuleScript)
local ParkThemes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ParkThemes") :: ModuleScript)

--- Vorplatz, Laternen, Portal und Terminal der Zusatz-Parks (21.12.2026). dino = wie bisher.
local rgb = Color3.fromRGB
local LOOK: { [string]: any } = {
	dino = {
		edge = rgb(138, 125, 104), gold = rgb(232, 169, 54), stone = rgb(201, 185, 154), tile = rgb(214, 199, 168),
		top = rgb(68, 206, 255), bottom = rgb(15, 104, 226), title = "DINO PARK", glow = rgb(41, 200, 183),
	},
	dragon = {
		edge = rgb(120, 40, 40), gold = rgb(244, 190, 72), stone = rgb(170, 162, 184), tile = rgb(190, 182, 202),
		top = rgb(226, 82, 62), bottom = rgb(128, 28, 40), title = "DRAGON PARK", glow = rgb(255, 170, 70),
		lamp = "D_Laterne", portal = "D_Portal", portalScale = 0.86, bowl = "D_Feuerschale",
	},
	ocean = {
		edge = rgb(30, 92, 116), gold = rgb(255, 214, 120), stone = rgb(214, 204, 176), tile = rgb(228, 220, 194),
		top = rgb(64, 226, 214), bottom = rgb(16, 92, 150), title = "OCEAN PARK", glow = rgb(90, 240, 230),
		lamp = "M_Laterne", portal = "M_Portal", portalScale = 0.82,
	},
}
local SnowPark = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("SnowPark") :: ModuleScript) :: any

--- Lobby-Modelle (Zeitportal, Laterne, Bank, ...) aus ReplicatedStorage.ParkModels (kopiert von ParkService/Tycoon).
local function lobbyModel(name: string): Model?
	local root = ReplicatedStorage:FindFirstChild("ParkModels")
	local m = root and root:FindFirstChild(name)
	return if m and m:IsA("Model") then m:Clone() else nil
end

--- Stellt ein Modell mit der Unterkante seiner sichtbaren Teile auf cf (minus sink), verankert.
local function standOn(m: Model, cf: CFrame, scale: number, sink: number, collide: boolean): Model
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	local low = math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = collide and d.Transparency < 1
			d.CanTouch = false
			if d.Transparency < 1 then
				local s = d.Size / 2
				for _, cx in { -1, 1 } do
					for _, cy in { -1, 1 } do
						for _, cz in { -1, 1 } do
							low = math.min(low, (d.CFrame * Vector3.new(s.X * cx, s.Y * cy, s.Z * cz)).Y)
						end
					end
				end
			end
		end
	end
	if low < math.huge then
		m:PivotTo(cf + Vector3.new(0, cf.Position.Y - low - sink, 0))
	end
	return m
end

local C = table.clone(ParkConfig.colors)
C.steel = Color3.fromRGB(98, 59, 40)
C.steelDark = Color3.fromRGB(59, 43, 47)
C.concrete = Color3.fromRGB(174, 104, 63)
C.wire = Color3.fromRGB(94, 179, 152)
C.wireDim = Color3.fromRGB(56, 129, 113)
C.leaf = Color3.fromRGB(58, 169, 68)
C.leafLight = Color3.fromRGB(153, 219, 65)
C.leafDark = Color3.fromRGB(23, 120, 89)
C.fern = Color3.fromRGB(43, 177, 92)
C.warnBlack = Color3.fromRGB(58, 37, 39)
C.warnYellow = Color3.fromRGB(255, 190, 42)
C.spawn = Color3.fromRGB(41, 200, 183)
C.screen = Color3.fromRGB(93, 225, 183)
local M = Enum.Material

export type Options = {
	ownerName: string,
	isMine: boolean,
	settings: ParkConfig.RenderSettings,
	parent: Instance,
	onTerminal: () -> (),
	onReturn: () -> (),
}

export type Scenery = {
	plotIndex: number,
	folder: Folder,
	step: (dt: number, focus: Vector3?) -> (),
	setDisplayCount: (count: number) -> (),
	isBuilt: () -> boolean,
	destroy: () -> (),
}

local Scenery = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }
rayParams.IgnoreWater = false

type PartOpts = {
	name: string?,
	shape: Enum.PartType?,
	collide: boolean?,
	transparency: number?,
	shadow: boolean?,
	wedge: boolean?,
}

-- BEGIN BLENDER PARK
local kit: { [string]: { { any } } } = {
	Mesa = {
		{"Rock","935845",0,25.5,-4,31,59,25,0,0},
		{"Sod","A6DB35",0,55.5,-4,33,3.2,27,0,0},
		{"Strata","D98D56",0,51,-4,31.7,2.4,25.7,0,0},
		{"Runner","68B726",-6.82,53,9.1,7.44,4,1.12,0,0},
		{"Runner","429E39",7.44,49.5,9.1,3.72,11,1.12,0,0},
		{"Rock","A66C4B",-12,15.5,4,18,39,22,0,0},
		{"Sod","66C432",-12,35.5,4,20,3.2,24,0,0},
		{"Strata","D98D56",-12,31,4,18.7,2.4,22.7,0,0},
		{"Runner","68B726",-15.96,30.5,15.6,4.32,9,1.12,0,0},
		{"Runner","429E39",-7.68,32,15.6,2.16,6,1.12,0,0},
		{"Rock","AA6850",13,19,4,19,46,20,0,0},
		{"Sod","88CF27",13,42.5,4,21,3.2,22,0,0},
		{"Strata","D98D56",13,38,4,19.7,2.4,20.7,0,0},
		{"Runner","68B726",8.82,40,14.6,4.56,4,1.12,0,0},
		{"Runner","429E39",17.56,36.5,14.6,2.28,11,1.12,0,0},
		{"Rock","784447",1,8.5,11,21,25,12,0,0},
		{"Sod","57B334",1,21.5,11,23,3.2,14,0,0},
		{"Strata","D98D56",1,17,11,21.7,2.4,12.7,0,0},
		{"Runner","68B726",-3.62,16.5,17.6,5.04,9,1.12,0,0},
		{"Runner","429E39",6.04,18,17.6,2.52,6,1.12,0,0},
	},
	Cascade = {
		{"Column","965D46",-15,9,-2,11,30,12,0,0},
		{"Sod","67BC43",-15,24.3,-2,11.9,1.6,13,0,0},
		{"Strata","C38255",-15,21,-2,11.6,2,12.6,0,0},
		{"Column","684857",-9,15.5,-7,9,43,12,0,0},
		{"Sod","67BC43",-9,37.3,-7,9.9,1.6,13,0,0},
		{"Strata","C38255",-9,34,-7,9.6,2,12.6,0,0},
		{"Column","965D46",2,12,-6,17,36,12,0,0},
		{"Sod","67BC43",2,30.3,-6,17.9,1.6,13,0,0},
		{"Column","684857",13,13.5,-5,8,39,12,0,0},
		{"Sod","67BC43",13,33.3,-5,8.9,1.6,13,0,0},
		{"Strata","C38255",13,30,-5,8.6,2,12.6,0,0},
		{"Column","965D46",18,4.5,-1,9,21,12,0,0},
		{"Sod","67BC43",18,15.3,-1,9.9,1.6,13,0,0},
		{"Strata","C38255",18,12,-1,9.6,2,12.6,0,0},
		{"Falls","2BACD8",-5.5,14.7,1,2.2,32.6,1.65,0,0},
		{"Pool","62E4F6",-5.5,31.4,-2,2.15,0.9,7,0,0},
		{"Foam","DBFFFF",-5.5,0.3,2.4,3.6,2,4,0,10},
		{"Falls","72EDFF",-3.5,14.7,1.23,2.2,32.6,1.65,0,0},
		{"Pool","62E4F6",-3.5,31.4,-2,2.15,0.9,7,0,0},
		{"Foam","DBFFFF",-3.5,0.3,3.4,3.6,2.45,4,17,-10},
		{"Falls","37D6EB",-1.5,14.7,1.46,2.2,32.6,1.65,0,0},
		{"Pool","62E4F6",-1.5,31.4,-2,2.15,0.9,7,0,0},
		{"Foam","DBFFFF",-1.5,0.3,2.4,3.6,2.9,4,34,10},
		{"Falls","ABF7FF",0.5,14.7,1,2.2,32.6,1.65,0,0},
		{"Pool","62E4F6",0.5,31.4,-2,2.15,0.9,7,0,0},
		{"Foam","DBFFFF",0.5,0.3,3.4,3.6,2,4,51,-10},
		{"Falls","2BACD8",2.5,14.7,1.23,2.2,32.6,1.65,0,0},
		{"Pool","62E4F6",2.5,31.4,-2,2.15,0.9,7,0,0},
		{"Foam","DBFFFF",2.5,0.3,2.4,3.6,2.45,4,68,10},
		{"Falls","72EDFF",4.5,14.7,1.46,2.2,32.6,1.65,0,0},
		{"Pool","62E4F6",4.5,31.4,-2,2.15,0.9,7,0,0},
		{"Foam","DBFFFF",4.5,0.3,3.4,3.6,2.9,4,85,-10},
		{"Vine","298852",-16,19,4.4,1.45,11,1.7,0,0},
		{"Vine","46AE4E",-13.8,21,4.4,1.45,7,1.7,0,0},
		{"Vine","298852",-9,32,-0.6,1.45,11,1.7,0,0},
		{"Vine","46AE4E",-6.8,34,-0.6,1.45,7,1.7,0,0},
		{"Vine","298852",13,27.5,1.4,1.45,12,1.7,0,0},
		{"Vine","46AE4E",15.2,29.5,1.4,1.45,8,1.7,0,0},
		{"Vine","298852",18,10.5,5.4,1.45,10,1.7,0,0},
		{"Vine","46AE4E",20.2,12.5,5.4,1.45,6,1.7,0,0},
	},
	Crown = {
		{"Leaf","218A47",0,0,-0,14,6,12,0,0},
		{"Leaf","45B942",-3,2,2,10,6,11,0,0},
		{"Leaf","74CF37",4,2,-2,8,5,10,0,0},
		{"Leaf","AAE835",0,5,-0,9,4,8,0,0},
	},
	Bloom = {
		{"Leaf","B62A70",0,0,-0,13,6,12,0,0},
		{"Leaf","F45791",-4,2,1,10,5,10,0,0},
		{"Leaf","F03378",4,2,-2,9,6,10,0,0},
		{"Leaf","FF98B0",0,5,-0,10,4,9,0,0},
	},
	Gate = {
		{"Tile","653B33",0,0,-0,51,1.5,14,0,0},
		{"Tile","B04425",0,1.3,-0,47,1.5,11,0,0},
		{"Tile","DD5825",0,2.6,-0,43,1.5,8,0,0},
		{"Tile","FC9036",0,3.9,-0,39,1.5,5,0,0},
		{"Ivory","FFF1B2",-15,2,-0,2.2,7,2.2,0,20},
		{"Ivory","FFF1B2",-18.3,3.6,-0,2.2,7,2.2,0,25},
		{"Ivory","FFF1B2",-21.6,5.2,-0,2.2,7,2.2,0,30},
		{"Pennant","009E95",-23,-7,1,4,12,0.8,0,0},
		{"Trim","FFCF48",-23,-12.5,1.05,4,1,0.9,0,0},
		{"Diamond","FFDF54",-23,-6,1.53,2,2,0.3,0,45},
		{"Ivory","FFF1B2",15,2,-0,2.2,7,2.2,0,-20},
		{"Ivory","FFF1B2",18.3,3.6,-0,2.2,7,2.2,0,-25},
		{"Ivory","FFF1B2",21.6,5.2,-0,2.2,7,2.2,0,-30},
		{"Pennant","009E95",23,-7,1,4,12,0.8,0,0},
		{"Trim","FFCF48",23,-12.5,1.05,4,1,0.9,0,0},
		{"Diamond","FFDF54",23,-6,1.53,2,2,0.3,0,45},
		{"Medallion","FCB727",0,2.6,-5,7.3,7.3,1.1,0,45},
		{"Track","4D302C",0,2,-5.7,2.1,3,0.6,0,0},
		{"Track","4D302C",-1.45,3.55,-5.7,1,2,0.6,0,24},
		{"Track","4D302C",0,4,-5.7,1,2,0.6,0,0},
		{"Track","4D302C",1.45,3.55,-5.7,1,2,0.6,0,-24},
		{"Medallion","FCB727",0,2.6,5,7.3,7.3,1.1,0,45},
		{"Track","4D302C",0,2,5.7,2.1,3,0.6,0,0},
		{"Track","4D302C",-1.45,3.55,5.7,1,2,0.6,0,24},
		{"Track","4D302C",0,4,5.7,1,2,0.6,0,0},
		{"Track","4D302C",1.45,3.55,5.7,1,2,0.6,0,-24},
	},
}
-- END BLENDER PARK

function Scenery.new(plotIndex: number, opts: Options): Scenery
	local S = opts.settings
	local base = ParkConfig.getPlotCFrame(plotIndex)
	local half = ParkConfig.size / 2
	local fence = ParkConfig.fence
	local front = ParkConfig.front
	local land = ParkConfig.getLandscape()
	local themeId = ParkThemes.of(plotIndex)
	local look = LOOK[themeId]
	local tail = if S.density < 0.9 then "_Handy" else ""

	local folder = Instance.new("Folder")
	folder.Name = "Plot_" .. tostring(plotIndex)
	folder.Parent = opts.parent

	local function sub(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = folder
		return f
	end
	local fenceFolder = sub("Fence")
	local gateFolder = sub("Gate")
	local frontFolder = sub("Front")
	local natureFolder = sub("Nature")

	local alive = true
	local queue: { () -> () } = {}
	local queuePos = 1

	-- Animierte Dinge
	local wires: { { part: BasePart, dimUntil: number } } = {}
	local wirePoints: { CFrame } = {}
	local beacons: { { part: BasePart, phase: number } } = {}
	local portalCF: CFrame? = nil -- Rückkehr-Portal: hindurchlaufen bringt zurück in die Lobby
	local portalArmed = false
	local portalNext = 0
	local swirl: BasePart? = nil
	local swirlBase: CFrame? = nil
	local spinners: { { part: BasePart, base: CFrame, speed: number } } = {}
	local pressSign: BillboardGui? = nil
	-- Auto-Öffnen am Terminal (14.12.2026): Anker und Zustand (true = beim nächsten Betreten öffnen)
	local terminalAnchor: Attachment? = nil
	local terminalArmed: boolean? = nil
	local sparkPart: Part? = nil
	local sparkEmitter: ParticleEmitter? = nil
	local sparkLight: PointLight? = nil
	local nextSpark = 0
	local sparkOffAt = 0
	local countLabel: TextLabel? = nil
	local pendingCount: number? = nil
	local clock = 0

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------

	local function W(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end

	--- Bodenhöhe (lokal) an x, z.
	local function ground(x: number, z: number): number
		local world = base * Vector3.new(x, 0, z)
		local hit = Workspace:Raycast(world + Vector3.new(0, 80, 0), Vector3.new(0, -160, 0), rayParams)
		if hit and hit.Material ~= M.Water then
			return hit.Position.Y - base.Position.Y
		end
		return ParkConfig.groundHeight(x, z)
	end

	-- Dieselbe Noppenfolie wie auf Eiern und Dinosauriern.
	-- 14.12.2026 (Wunsch des Nutzers): Noppen im Park aus. Zum Einschalten PARK_STUDS = true.
	local PARK_STUDS = false
	local function studs(p: BasePart, face: Enum.NormalId, tile: number, alpha: number)
		if not PARK_STUDS then return end
		local t = Instance.new("Texture")
		t.Texture = "rbxassetid://125433956941261"
		t.Face = face
		t.StudsPerTileU = tile
		t.StudsPerTileV = tile
		t.Transparency = alpha
		t.Parent = p
	end

	local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, o: PartOpts?): BasePart
		local p: BasePart
		if o and o.wedge then
			p = Instance.new("WedgePart")
		else
			local pp = Instance.new("Part")
			if o and o.shape then
				pp.Shape = o.shape
			end
			p = pp
		end
		p.Name = (o and o.name) or "Part"
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = if o and o.collide ~= nil then o.collide else false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = if o and o.shadow ~= nil then (o.shadow and S.castShadow) else false
		if o and o.transparency then
			p.Transparency = o.transparency
		end
		if p.Name == "Trail" or p.Name == "Plaza" then
			studs(p, Enum.NormalId.Top, 4, .54)
		elseif p.Name == "Needles" or p.Name == "Bush" then
			p.TopSurface = Enum.SurfaceType.Studs
		end
		p.Parent = parent
		return p
	end


	-- Blender-Kit in lokalen Koordinaten. Diese Kulisse ändert weder
	-- Kollision noch die Terrain-Abfragen der Parkbewohner.
	local function place(key: string, origin: CFrame, scale: number, parent: Instance, heightScale: number?)
		local sy = heightScale or scale
		for i, v in kit[key] do
			local tag = v[1]
			local cf = origin * CFrame.new(v[3]*scale,v[4]*sy,v[5]*scale)
				* CFrame.Angles(0, math.rad(v[9]), 0) * CFrame.Angles(0,0,math.rad(v[10]))
			local size = Vector3.new(v[6]*scale,v[7]*sy,v[8]*scale)
			local obj = part(parent, size, cf, Color3.fromHex(v[2]), M.SmoothPlastic, {
				name = tag, shadow = tag == "Leaf" or key == "Gate",
			})
			if tag == "Sod" or tag == "Leaf" or tag == "Tile" then
				studs(obj,Enum.NormalId.Top,6,.48)
				if tag ~= "Leaf" then
					studs(obj,Enum.NormalId.Back,6,.48)
				end
			elseif tag == "Rock" or tag == "Column" or tag == "Runner" or tag == "Vine" then
				studs(obj,Enum.NormalId.Back,6,.52)
			elseif tag == "Falls" then
				obj.Transparency = .14
				local spray = Instance.new("ParticleEmitter")
				spray.Name = "Stream"
				spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				spray.Rate = if S.density < .9 then 2 else 5
				spray.Lifetime = NumberRange.new(.3, .58)
				spray.Speed = NumberRange.new(18, 27)
				spray.EmissionDirection = Enum.NormalId.Bottom
				spray.Orientation = Enum.ParticleOrientation.VelocityParallel
				spray.Squash = NumberSequence.new(-2)
				spray.Size = NumberSequence.new(1.3*scale, 0)
				spray.Transparency = NumberSequence.new(.32, 1)
				spray.Parent = obj
			elseif tag == "Foam" and i % 2 == 0 then
				local spray = Instance.new("ParticleEmitter")
				spray.Name = "Spray"
				spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
				spray.Rate = 4
				spray.Lifetime = NumberRange.new(.55, .95)
				spray.Speed = NumberRange.new(3, 6)
				spray.SpreadAngle = Vector2.new(45,45)
				spray.Size = NumberSequence.new(3*scale, 6*scale)
				spray.Transparency = NumberSequence.new(.55, 1)
				spray.Parent = obj
			end
		end
	end

	local function surfaceText(target: BasePart, face: Enum.NormalId, ppu: number, build: (gui: SurfaceGui) -> ())
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Gui_" .. face.Name
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = ppu
		gui.LightInfluence = 0
		gui.MaxDistance = 220
		build(gui)
		gui.Parent = target
	end

	local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3, font: Enum.Font, bg: Color3?): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = if bg then 0 else 1
		if bg then
			l.BackgroundColor3 = bg
		end
		l.BorderSizePixel = 0
		l.Position = pos
		l.Size = size
		l.Text = text
		l.TextColor3 = color
		l.TextScaled = true
		l.Font = font
		if not bg and color ~= C.warnBlack and text ~= "▼" then
			local edge = Instance.new("UIStroke")
			edge.Thickness = 3
			edge.Color = Color3.fromRGB(16,12,26)
			edge.Parent = l
		end
		l.Parent = parent
		return l
	end

	local skipAdd = false -- Park zum Ausbauen: alte feste Teile (Elektrozaun, Tor, Natur) nicht bauen
	local function add(fn: () -> ())
		if skipAdd then
			return
		end
		table.insert(queue, fn)
	end

	--- Freie Dino-Plätze (Park zum Ausbauen: Attribut Tycoon_cap am Parzellen-Modell des Servers).
	local function capText(): string
		if TYC then
			local root = Workspace:FindFirstChild(ParkConfig.world.folderName)
			local model = root and root:FindFirstChild("Plot_" .. tostring(plotIndex))
			local cap = model and model:GetAttribute("Tycoon_cap")
			if type(cap) == "number" then
				return tostring(cap)
			end
		end
		return tostring(ParkConfig.slotCount)
	end

	skipAdd = TYC
	---------------------------------------------------------------------------
	-- Elektrozaun
	---------------------------------------------------------------------------

	local fh = fence.height
	local insulators = S.density >= 0.9

	local function warningSign(cf: CFrame)
		local sign = part(fenceFolder, Vector3.new(5, 3.6, 0.25), cf, C.warnYellow, M.SmoothPlastic, { name = "WarningSign" })
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			surfaceText(sign, face, 24, function(gui)
				local frame = Instance.new("Frame")
				frame.Size = UDim2.fromScale(1, 1)
				frame.BackgroundColor3 = C.warnYellow
				frame.BorderSizePixel = 0
				frame.Parent = gui
				local stroke = Instance.new("UIStroke")
				stroke.Thickness = 5
				stroke.Color = C.warnBlack
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Parent = frame
				label(frame, "GEFAHR", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), C.warnYellow, Enum.Font.FredokaOne, C.warnBlack)
				label(frame, ParkConfig.text.warning, UDim2.fromScale(0.04, 0.36), UDim2.fromScale(0.92, 0.34), C.warnBlack, Enum.Font.FredokaOne)
				label(frame, ParkConfig.text.warningSub, UDim2.fromScale(0.1, 0.72), UDim2.fromScale(0.8, 0.2), C.warnBlack, Enum.Font.FredokaOne)
			end)
		end
	end

	local function post(x: number, z: number, inward: Vector3, index: number)
		local gy = ground(x, z)
		local fs = fence.footSize
		part(fenceFolder, Vector3.new(fs.X, fs.Y + 2, fs.X), W(x, gy + fs.Y / 2 - 1, z), C.concrete, M.Concrete, { name = "Foot", collide = true })
		part(
			fenceFolder,
			Vector3.new(fence.postSize, fh, fence.postSize),
			W(x, gy + fh / 2, z),
			C.steel,
			M.Metal,
			{ name = "Post", collide = true, shadow = true }
		)
		part(fenceFolder, Vector3.new(2.3, 0.7, 2.3), W(x, gy + fh + 0.35, z), C.steelDark, M.Metal, { name = "Cap" })
		-- Ausleger nach innen mit leuchtender Spitze (wie der grüne Streifen im Vorbild)
		local arm = W(x, gy + fh - 0.5, z) * CFrame.new(inward * 1.2)
		part(fenceFolder, Vector3.new(0.5, 0.5, 0.5) + Vector3.new(math.abs(inward.X), 0, math.abs(inward.Z)) * 2, arm, C.steelDark, M.Metal, { name = "Arm" })
		if insulators and index % 2 == 0 then
			for _, wy in fence.wireHeights do
				local pos = W(x, gy + wy, z) * CFrame.new(inward * 0.95)
				part(fenceFolder, Vector3.new(0.7, 0.7, 0.7), pos, Color3.fromRGB(235, 235, 225), M.SmoothPlastic, { name = "Insulator" })
				if index % 2 == 0 then
					table.insert(wirePoints, pos)
				end
			end
		end
	end

	--- Ein Zaunstück von a nach b (lokal, auf Y 0) mit Pfosten an beiden Enden und dazwischen.
	local function run(a: Vector2, b: Vector2, inward: Vector3, segments: number, firstIndex: number)
		local dir = b - a
		local len = dir.Magnitude
		local mid = (a + b) / 2
		local yaw = math.atan2(-dir.X, -dir.Y)
		local gy = ground(mid.X, mid.Y)
		local rot = CFrame.Angles(0, yaw, 0)
		local function along(y: number, offset: Vector3): CFrame
			return W(mid.X, gy + y, mid.Y) * CFrame.new(offset) * rot
		end
		add(function()
			-- Gitter (halb durchsichtig) und Querstreben
			part(fenceFolder, Vector3.new(0.25, fh - 1.6, len), along((fh - 1.6) / 2 + 0.8, Vector3.zero), C.mesh, M.DiamondPlate, {
				name = "Mesh",
				transparency = 0.75,
				collide = true,
			})
			for _, ry in fence.railHeights do
				part(fenceFolder, Vector3.new(0.6, 0.6, len), along(ry, Vector3.zero), C.steelDark, M.Metal, { name = "Rail" })
			end
			part(fenceFolder, Vector3.new(0.5, 0.5, len), along(fh / 2, Vector3.zero), C.steelDark, M.Metal, { name = "Rail" })
			-- Leuchtende Stromleitungen (innen) und leuchtende Kante oben
			for _, wy in fence.wireHeights do
				local wire = part(fenceFolder, Vector3.new(fence.wireThickness, fence.wireThickness, len), along(wy, inward * 0.95), C.wire, M.SmoothPlastic, {
					name = "Wire",
				})
				table.insert(wires, { part = wire, dimUntil = 0 })
			end
			local topWire = part(fenceFolder, Vector3.new(0.3, 0.3, len), along(fh - 0.5, inward * 2.2), C.wire, M.SmoothPlastic, { name = "Wire" })
			table.insert(wires, { part = topWire, dimUntil = 0 })
		end)
		for i = 0, segments do
			local t = i / segments
			local p = a + dir * t
			add(function()
				post(p.X, p.Y, inward, firstIndex + i)
			end)
			if i < segments and (firstIndex + i) % fence.signEvery == 2 then
				local s = a + dir * ((i + 0.5) / segments)
				add(function()
					local sy = ground(s.X, s.Y)
					warningSign(W(s.X, sy + 5.5, s.Y) * CFrame.new(-inward * 0.45) * rot * CFrame.Angles(0, math.pi / 2, 0))
				end)
			end
		end
	end

	local segs = fence.segmentsPerSide
	local spacing = ParkConfig.size / segs
	run(Vector2.new(-half, -half), Vector2.new(half, -half), Vector3.new(0, 0, 1), segs, 0)
	run(Vector2.new(-half, -half), Vector2.new(-half, half), Vector3.new(1, 0, 0), segs, 100)
	run(Vector2.new(half, -half), Vector2.new(half, half), Vector3.new(-1, 0, 0), segs, 200)
	-- Vorn: zwei Stücke bis zu den Tor-Pfeilern
	local gateHalf = fence.gateWidth / 2
	local pillar = fence.gatePillar
	local frontEnd = gateHalf + pillar.X
	local frontSegs = math.max(1, math.floor((half - frontEnd) / spacing + 0.5))
	run(Vector2.new(-half, half), Vector2.new(-frontEnd, half), Vector3.new(0, 0, -1), frontSegs, 300)
	run(Vector2.new(frontEnd, half), Vector2.new(half, half), Vector3.new(0, 0, -1), frontSegs, 400)

	---------------------------------------------------------------------------
	-- Tor
	---------------------------------------------------------------------------

	add(function()
		local gy = ground(0, half)
		place("Gate", W(0, gy+pillar.Y+.45, half), 1, gateFolder)
		for _, side in { -1, 1 } do
			local px = side * (gateHalf + pillar.X / 2)
			local pc = W(px, gy + pillar.Y / 2, half)
			part(gateFolder, pillar, pc, C.concrete, M.Concrete, { name = "Pillar", collide = true, shadow = true })
			-- Warnstreifen (gelb/schwarz) unten und oben
			for i = 0, 2 do
				local color = if i == 1 then C.warnYellow else C.warnBlack
				part(gateFolder, Vector3.new(pillar.X + 0.3, 1.4, pillar.Z + 0.3), W(px, gy + 1.5 + i * 1.4, half), color, M.SmoothPlastic, {
					name = "Stripe",
				})
				part(gateFolder, Vector3.new(pillar.X + 0.3, 1.0, pillar.Z + 0.3), W(px, gy + pillar.Y - 3 + i * 1.0, half), color, M.SmoothPlastic, {
					name = "Stripe",
				})
			end
			-- Stahlkanten
			for _, cx in { -1, 1 } do
				for _, cz in { -1, 1 } do
					part(gateFolder, Vector3.new(0.6, pillar.Y, 0.6), W(px + cx * pillar.X / 2, gy + pillar.Y / 2, half + cz * pillar.Z / 2), C.steel, M.Metal, {
						name = "Edge",
					})
				end
			end
			-- Warnleuchte oben (dreht sich)
			part(gateFolder, Vector3.new(3, 1.2, 3), W(px, gy + pillar.Y + 0.6, half), C.steelDark, M.Metal, { name = "BeaconBase" })
			local dome = part(gateFolder, Vector3.new(2.4, 2.4, 2.4), W(px, gy + pillar.Y + 2, half), C.gateLight, M.Neon, {
				name = "Beacon",
				transparency = 0.15,
			})
			local beam = Instance.new("SpotLight")
			beam.Color = C.gateLight
			beam.Range = 40
			beam.Angle = 50
			beam.Brightness = .45
			beam.Face = Enum.NormalId.Front
			beam.Parent = dome
			table.insert(beacons, { part = dome, phase = if side < 0 then 0 else math.pi })
			-- Flutlicht auf den Weg (innen und aussen)
			for _, dz in { -1, 1 } do
				local lamp = part(
					gateFolder,
					Vector3.new(2.2, 1.4, 1.2),
					W(px - side * (pillar.X / 2 + 0.2), gy + pillar.Y - 9, half + dz * 2.5) * CFrame.Angles(math.rad(-50), 0, 0),
					Color3.fromRGB(255, 250, 230),
					M.Neon,
					{ name = "Floodlight" }
				)
				local spot = Instance.new("SpotLight")
				spot.Color = Color3.fromRGB(255, 244, 220)
				spot.Range = 45
				spot.Angle = 70
				spot.Brightness = .40
				spot.Face = Enum.NormalId.Front
				spot.Parent = lamp
				lamp.CFrame = CFrame.lookAt(lamp.Position, (W(0, gy, half + dz * 16)).Position)
			end
		end
		-- Querträger und Schild
		local beamW = fence.gateWidth + 2 * pillar.X
		part(gateFolder, Vector3.new(beamW + 2, 3, pillar.Z), W(0, gy + pillar.Y - 1.5, half), C.steel, M.DiamondPlate, { name = "Beam", shadow = true })
		local sign = part(gateFolder, Vector3.new(fence.gateWidth - 2, 7, 0.8), W(0, gy + pillar.Y - 7, half), C.warnBlack, M.Metal, { name = "GateSign" })
		for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
			surfaceText(sign, face, 22, function(gui)
				local frame = Instance.new("Frame")
				frame.Size = UDim2.fromScale(1, 1)
				frame.BackgroundColor3 = Color3.fromRGB(32, 55, 52)
				frame.BorderSizePixel = 0
				frame.Parent = gui
				local stroke = Instance.new("UIStroke")
				stroke.Thickness = 6
				stroke.Color = C.warnYellow
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Parent = frame
				label(frame, ParkConfig.text.gateTitle, UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.9, 0.56), C.warnYellow, Enum.Font.FredokaOne)
				label(frame, "of " .. opts.ownerName, UDim2.fromScale(0.1, 0.62), UDim2.fromScale(0.8, 0.3), C.signText, Enum.Font.FredokaOne)
			end)
		end
		-- Offene Torflügel (nach innen geschwenkt), Gitter, Rahmen, Leuchtstreifen, Warn-Pfeile
		local leafLen = gateHalf
		local leafH = 20
		local openAngle = math.rad(78)
		for _, side in { -1, 1 } do
			local hinge = Vector3.new(side * gateHalf, gy, half)
			local dir = Vector3.new(-side * math.cos(openAngle), 0, -math.sin(openAngle))
			local center = hinge + dir * (leafLen / 2)
			local cf = base * CFrame.lookAt(center + Vector3.new(0, leafH / 2 + 0.6, 0), center + Vector3.new(0, leafH / 2 + 0.6, 0) + dir)
			part(gateFolder, Vector3.new(0.25, leafH - 1, leafLen - 1), cf, C.mesh, M.DiamondPlate, { name = "GateMesh", transparency = 0.45, collide = true })
			for _, y in { -leafH / 2, leafH / 2 } do
				part(gateFolder, Vector3.new(0.8, 0.8, leafLen), cf * CFrame.new(0, y, 0), C.steel, M.Metal, { name = "GateFrame" })
			end
			for _, z in { -leafLen / 2, leafLen / 2 } do
				part(gateFolder, Vector3.new(0.8, leafH, 0.8), cf * CFrame.new(0, 0, z), C.steel, M.Metal, { name = "GateFrame" })
			end
			part(gateFolder, Vector3.new(0.9, leafH * 1.05, 0.5), cf * CFrame.Angles(math.atan2(leafLen, leafH), 0, 0), C.steel, M.Metal, {
				name = "GateBrace",
			})
			local glow = part(gateFolder, Vector3.new(0.4, 0.4, leafLen - 0.6), cf * CFrame.new(0, leafH / 2 - 1.4, 0), C.wire, M.SmoothPlastic, { name = "Wire" })
			table.insert(wires, { part = glow, dimUntil = 0 })
			local chevron = part(gateFolder, Vector3.new(0.4, 3.4, leafLen * 0.62), cf * CFrame.new(0, -2, 0), C.warnYellow, M.SmoothPlastic, {
				name = "Chevron",
			})
			for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
				surfaceText(chevron, face, 20, function(gui)
					label(gui, if side < 0 then ">>>" else "<<<", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.warnBlack, Enum.Font.FredokaOne)
				end)
			end
		end
	end)

	skipAdd = false
	---------------------------------------------------------------------------
	-- Vorplatz: Ankunftskreis, Terminal, Rückkehr-Portal, Laternen
	---------------------------------------------------------------------------

	add(function()
		-- 20.12.2026 (Wunsch des Nutzers: Vorplatz im Lobby-Stil): heller Sandstein mit dunklem Rand, Goldkante und
		-- Plattenmuster statt grauem Pflaster.
		local pz = half + front.plazaDepth / 2
		local py = ground(0, pz) - .06
		local pw = front.plazaHalfWidth * 2
		part(frontFolder, Vector3.new(pw, .42, front.plazaDepth), W(0, py, pz), look.edge, M.SmoothPlastic, { name = "Plaza", collide = true })
		part(frontFolder, Vector3.new(pw - 3, .5, front.plazaDepth - 3), W(0, py + .05, pz), look.gold, M.SmoothPlastic, { name = "PlazaGold" })
		part(frontFolder, Vector3.new(pw - 4.2, .56, front.plazaDepth - 4.2), W(0, py + .08, pz), look.stone, M.SmoothPlastic, { name = "PlazaStone", collide = true })
		local tilesX = math.floor((pw - 6) / 8)
		local tilesZ = math.floor((front.plazaDepth - 6) / 8)
		for ix = 0, tilesX - 1 do
			for iz = 0, tilesZ - 1 do
				if (ix + iz) % 2 == 0 then
					local tx = -((tilesX - 1) * 8) / 2 + ix * 8
					local tz = pz - ((tilesZ - 1) * 8) / 2 + iz * 8
					part(frontFolder, Vector3.new(7.6, .1, 7.6), W(tx, py + .38, tz), look.tile, M.SmoothPlastic, { name = "PlazaTile" })
				end
			end
		end
		-- 21.12.2026 (Wunsch des Nutzers): keine sichtbare Spawnplatte mehr, man kommt direkt auf dem Pflaster an.
		-- Laternen, Bänke, Pflanzkübel und Feuerschalen der Lobby am Rand des Vorplatzes (20.12.2026)
		local deckY = py + .43
		local function deco(name: string, x: number, z: number, yaw: number, scale: number)
			if themeId ~= "dino" then
				-- eigene Laternen und Schalen; Bänke und Kübel der Lobby passen nur in den Dino-Park
				local own = if name == "Laterne" then look.lamp elseif name == "Feuerschale" then look.bowl else nil
				if own then
					local m = ParkPixel.place(own .. tail, W(x, deckY, z) * CFrame.Angles(0, yaw, 0), scale * 0.95, frontFolder, { collide = true, shadow = 1.5 })
					if name == "Laterne" then
						local head = m:FindFirstChildWhichIsA("BasePart")
						local bulb = Instance.new("Attachment")
						bulb.Position = Vector3.new(0, 5.6 * scale, 0)
						bulb.Parent = head
						if head then
							bulb.WorldPosition = W(x, deckY + 5.6 * scale, z).Position
						end
						local pl = Instance.new("PointLight")
						pl.Color = look.glow
						pl.Range = 18
						pl.Brightness = .42
						pl.Parent = bulb
					end
				end
				return true
			end
			local m = lobbyModel(name)
			if m then
				standOn(m, W(x, deckY, z) * CFrame.Angles(0, yaw, 0), scale, 0.05, true).Parent = frontFolder
				return true
			end
			return false
		end
		for _, lx in { -front.plazaHalfWidth + 4, front.plazaHalfWidth - 4 } do
			for _, lz in { half + 10, half + front.plazaDepth - 8 } do
				if not deco("Laterne", lx, lz, if lx < 0 then math.pi / 2 else -math.pi / 2, 1.25) then
					local ly = ground(lx, lz)
					part(frontFolder, Vector3.new(0.8, 12, 0.8), W(lx, ly + 6, lz), C.steelDark, M.Metal, { name = "LampPole", collide = true })
					local head = part(frontFolder, Vector3.new(1.8, 1.4, 1.8), W(lx, ly + 12.4, lz), Color3.fromRGB(255, 236, 190), M.Neon, { name = "Lamp" })
					local pl = Instance.new("PointLight")
					pl.Color = Color3.fromRGB(255, 226, 170)
					pl.Range = 24
					pl.Brightness = .42
					pl.Parent = head
				end
			end
		end
		local backZ = half + front.plazaDepth - 4
		for _, sx in { -1, 1 } do
			deco("Bank", sx * 44, backZ, math.pi, 1)
			deco("Pflanzkuebel", sx * 52, backZ, 0, 1)
			deco("Pflanzkuebel", sx * 36, backZ, 0, 1)
			deco("Laterne", sx * 14, half + 3, 0, 1.15)
			deco("Feuerschale", sx * (front.plazaHalfWidth - 4), half + front.plazaDepth / 2, 0, 1)
		end
	end)

	add(function()
		-- Terminal (neu 13.12.2026): Sockel, Säule HINTER dem senkrechten Bildschirm, schmale Leuchtkante, Schild darüber.
		-- Der Prompt sitzt in Griffhöhe vor dem Bildschirm. Ein schwebendes Schild zeigt von weitem,
		-- dass man hier drücken kann, und verschwindet, sobald der Prompt erscheint.
		local cf0 = ParkConfig.getTerminalCFrame(plotIndex)
		local lp = base:PointToObjectSpace(cf0.Position)
		local gy = ground(lp.X, lp.Z)
		local cf = cf0 + Vector3.new(0, gy, 0)
		-- 20.12.2026 (Wunsch des Nutzers: Terminal als schönes 3D-Modell im Stil von Portal und Zeitmaschine):
		-- Bausatz "Terminal" aus Shared/ParkKit (Blender-Entwurf). Vorderseite des Bausatzes (+Z) zur Park-Seite.
		local model = ParkKit.build("Terminal", cf * CFrame.Angles(0, math.pi, 0), frontFolder, { collide = true, shadow = true })
		model.Name = "Terminal"
		local screen = model:FindFirstChild("Screen") :: BasePart
		local housing = model:FindFirstChild("Stufe") :: BasePart
		local glow = Instance.new("PointLight")
		glow.Color = C.screen
		glow.Range = 12
		glow.Brightness = .3
		glow.Parent = screen
		surfaceText(screen, Enum.NormalId.Back, 40, function(gui)
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 1)
			frame.BackgroundColor3 = Color3.new(1,1,1)
			frame.BorderSizePixel = 0
			frame.Parent = gui
			local grad = Instance.new("UIGradient")
			grad.Color = ColorSequence.new(look.top, look.bottom)
			grad.Rotation = 90
			grad.Parent = frame
			label(frame, look.title, UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.88, 0.29), Color3.fromRGB(255, 235, 65), Enum.Font.FredokaOne)
			label(frame, if opts.isMine then "Your dinos in the park" else "Park of " .. opts.ownerName, UDim2.fromScale(0.05, 0.37), UDim2.fromScale(0.9, 0.17), Color3.new(1,1,1), Enum.Font.FredokaOne)
			countLabel = label(frame, "", UDim2.fromScale(0.1, 0.58), UDim2.fromScale(0.8, 0.33), Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		end)
		if pendingCount and countLabel then
			countLabel.Text = `{pendingCount} / {capText()}`
		end
		if opts.isMine then
			local anchor = Instance.new("Attachment")
			anchor.Name = "PromptAnchor"
			-- 19.12.2026: vorher 6.5 über dem Boden, dort lag der Hinweis im Bildschirm. Jetzt darunter und weiter vorn.
			anchor.Position = Vector3.new(0, 2.6, 4) -- 21.12.2026: 3 über dem Boden, vor dem Pult des neuen Bausatzes
			anchor.Parent = housing
			terminalAnchor = anchor
			local sign = Instance.new("BillboardGui")
			sign.Name = "PressHint"
			sign.Size = UDim2.fromOffset(160, 45)
			sign.StudsOffsetWorldSpace = Vector3.new(0, 17.2, 0)
			sign.MaxDistance = 90
			sign.LightInfluence = 0
			sign.Adornee = anchor
			local box = label(sign, "Display dinos", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.62), Color3.new(1,1,1), Enum.Font.FredokaOne, Color3.new(1,1,1))
			local gloss = Instance.new("UIGradient")
			gloss.Color = ColorSequence.new(Color3.fromRGB(180,255,60),Color3.fromRGB(60,187,14))
			gloss.Rotation = 90
			gloss.Parent = box
			local ink = Instance.new("UIStroke")
			ink.Thickness = 2
			ink.Color = Color3.fromRGB(14,11,23)
			ink.Parent = box
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 12)
			corner.Parent = box
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = C.warnBlack
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = box
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 10)
			pad.PaddingRight = UDim.new(0, 10)
			pad.PaddingTop = UDim.new(0, 5)
			pad.PaddingBottom = UDim.new(0, 5)
			pad.Parent = box
			local arrow = label(sign, "▼", UDim2.fromScale(0.4, 0.6), UDim2.fromScale(0.2, 0.4), C.warnYellow, Enum.Font.FredokaOne)
			arrow.TextStrokeTransparency = 0.2
			sign.Parent = anchor
			pressSign = sign
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = ParkConfig.text.terminalAction
			prompt.ObjectText = ParkConfig.text.terminalObject
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = S.promptDistance
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			prompt.PromptShown:Connect(function()
				sign.Enabled = false
			end)
			prompt.PromptHidden:Connect(function()
				sign.Enabled = true
			end)
			prompt.Triggered:Connect(function()
				opts.onTerminal()
			end)
		end
	end)

	add(function()
		-- Rückkehr-Portal: stehender Ring aus Segmenten, Strudel-Scheibe, Prompt
		local cf0 = ParkConfig.getReturnCFrame(plotIndex)
		local lp = base:PointToObjectSpace(cf0.Position)
		local gy = ground(lp.X, lp.Z)
		local cf = cf0 + Vector3.new(0, gy, 0)
		-- 20.12.2026 (Wunsch des Nutzers: Portal schwebte, Lobby-Stil): das Zeitportal der Lobby, verkleinert, mit der
		-- Unterkante seiner sichtbaren Teile 0.5 im Boden, auf einem runden Sockel. Fehlt das Modell: alter Ring.
		if look.portal then
			-- Zusatz-Parks: eigenes Pixel-Portal mit leuchtender Fläche, gleiche Bedienung (durchlaufen, Prompt, Klick)
			local pcf = cf * CFrame.new(0, .37, 0)
			local s = look.portalScale
			local pm = ParkPixel.place(look.portal .. tail, pcf * CFrame.new(0, -.1, 0), s, frontFolder, { shadow = 3 })
			pm.Name = "ReturnPortal"
			for _, sx in { -1, 1 } do
				part(frontFolder, Vector3.new(4.4, 14, 4), pcf * CFrame.new(sx * 7.4 * s, 7, 0), look.glow, M.SmoothPlastic, { name = "PortalSeite", transparency = 1, collide = true })
			end
			portalCF = pcf
			local middle = pcf * CFrame.new(0, 7.6 * s, 0)
			for i = 1, 2 do
				local disc = part(frontFolder, Vector3.new(8.4 * s / i ^ 0.5, 8.4 * s / i ^ 0.5, .16), middle * CFrame.new(0, 0, i * .12), if i == 1 then look.glow else look.glow:Lerp(Color3.new(0, 0, 0), .25), M.Neon, { name = "Strudel", transparency = if i == 1 then .55 else .35 })
				table.insert(spinners, { part = disc, base = disc.CFrame, speed = if i == 1 then .8 else -1.1 })
			end
			local core = part(frontFolder, Vector3.new(1, 1, 1), middle, look.glow, M.SmoothPlastic, { name = "PortalKern", transparency = 1 })
			local click = Instance.new("ClickDetector")
			click.MaxActivationDistance = 24
			click.MouseClick:Connect(function()
				opts.onReturn()
			end)
			click.Parent = pm
			local pl = Instance.new("PointLight")
			pl.Color = look.glow
			pl.Range = 20
			pl.Brightness = .5
			pl.Parent = core
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = if themeId == "dragon" then "Back to the Dragon World" else ParkConfig.text.returnAction
			prompt.ObjectText = ParkConfig.text.returnObject
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = S.promptDistance + 4
			prompt.RequiresLineOfSight = false
			prompt.Parent = core
			prompt.Triggered:Connect(function()
				opts.onReturn()
			end)
			return
		end
		local zp = lobbyModel("ZeitPortal")
		if zp then
			zp.Name = "ReturnPortal"
			for _, hide in { "Jura", "Kreide", "Eiszeit", "Drache", "DracheHaut" } do
				for _, d in zp:GetDescendants() do
					if d.Name == hide and d:IsA("BasePart") then
						d:Destroy()
					end
				end
			end
			-- 21.12.2026 (Wunsch des Nutzers): kein rundes Pad mehr, das Portal steht auf dem Pflaster. Gemessen wird an
			-- den Füssen (Teile "Teil"), nicht an den schwebenden Splittern (die liegen tiefer, darum schwebte es).
			-- 21.12.2026 (Wunsch des Nutzers): um 180 Grad gedreht, vorher zeigte es verkehrt herum.
			local pcf = cf * CFrame.new(0, .37, 0)
			standOn(zp, pcf, 0.5, 0, false)
			local low = math.huge
			for _, d in zp:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "Teil" then
					local c, s = d.CFrame, d.Size
					low = math.min(low, c.Position.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2)
				end
			end
			if low < math.huge then
				zp:PivotTo(zp:GetPivot() + Vector3.new(0, pcf.Position.Y - low - 0.08, 0))
			end
			zp.Parent = frontFolder
			-- Unsichtbare, einfache Kollision: links und rechts fest, die Mitte ist frei zum Durchlaufen (flache Stufen).
			for _, sx in { -1, 1 } do
				part(frontFolder, Vector3.new(4.4, 12, 4), pcf * CFrame.new(sx * 7.4, 6, 0), C.spawn, M.SmoothPlastic, { name = "PortalSeite", transparency = 1, collide = true })
			end
			part(frontFolder, Vector3.new(6, 0.5, 13), pcf * CFrame.new(0, 0.25, 0), C.spawn, M.SmoothPlastic, { name = "PortalStufe", transparency = 1, collide = true })
			part(frontFolder, Vector3.new(6, 1, 8), pcf * CFrame.new(0, 0.5, 0), C.spawn, M.SmoothPlastic, { name = "PortalStufe", transparency = 1, collide = true })
			portalCF = pcf
			local click = Instance.new("ClickDetector")
			click.MaxActivationDistance = 24
			click.MouseClick:Connect(function()
				opts.onReturn()
			end)
			click.Parent = zp
			local front = zp:FindFirstChild("StrudelAH") :: BasePart?
			for _, n in { "StrudelAH", "StrudelAV", "StrudelBH", "StrudelBV", "Trichter" } do
				local sp = zp:FindFirstChild(n)
				if sp and sp:IsA("BasePart") then
					sp.CanCollide = false
					table.insert(spinners, { part = sp, base = sp.CFrame, speed = if n:find("B") then -1.1 else 0.8 })
				end
			end
			if front then
				local pl = Instance.new("PointLight")
				pl.Color = C.spawn
				pl.Range = 20
				pl.Brightness = .35
				pl.Parent = front
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = ParkConfig.text.returnAction
				prompt.ObjectText = ParkConfig.text.returnObject
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = S.promptDistance + 4
				prompt.RequiresLineOfSight = false
				prompt.Parent = front
				prompt.Triggered:Connect(function()
					opts.onReturn()
				end)
			end
			return
		end
		local model = Instance.new("Model")
		model.Name = "ReturnPortal"
		model.Parent = frontFolder
		local radius, segments = 5.5, 14
		local center = cf * CFrame.new(0, radius + 1.2, 0)
		part(model, Vector3.new(8, 1, 3), cf * CFrame.new(0, 0.5, 0), C.concrete, M.Concrete, { name = "Base", collide = true })
		for i = 0, segments - 1 do
			local a = (i + 0.5) / segments * math.pi * 2
			local segLen = 2 * radius * math.sin(math.pi / segments) + 0.3
			part(model, Vector3.new(segLen, 1.1, 1.4), center * CFrame.Angles(0, 0, a) * CFrame.new(0, radius, 0), C.spawn, M.Neon, {
				name = "Ring",
			})
		end
		local disc = part(model, Vector3.new(0.3, 2 * radius - 0.6, 2 * radius - 0.6), center * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(120, 220, 255), M.Neon, {
			name = "Swirl",
			shape = Enum.PartType.Cylinder,
			transparency = 0.45,
		})
		swirl = disc
		swirlBase = disc.CFrame
		local pl = Instance.new("PointLight")
		pl.Color = C.spawn
		pl.Range = 16
		pl.Brightness = .25
		pl.Parent = disc
		local sign = part(model, Vector3.new(7, 1.6, 0.3), cf * CFrame.new(0, 2 * radius + 3.4, 0), C.steelDark, M.Metal, { name = "Sign" })
		surfaceText(sign, Enum.NormalId.Front, 30, function(gui)
			label(gui, "< LOBBY", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		end)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = ParkConfig.text.returnAction
		prompt.ObjectText = ParkConfig.text.returnObject
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = S.promptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = disc
		prompt.Triggered:Connect(function()
			opts.onReturn()
		end)
	end)

	skipAdd = TYC
	-- Funken (ein Teil, das zu zufälligen Isolatoren springt)
	if S.sparks then
		add(function()
			local p = Instance.new("Part")
			p.Name = "Spark"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Transparency = 1
			p.Size = Vector3.new(0.2, 0.2, 0.2)
			p.CFrame = W(0, -50, 0)
			local e = Instance.new("ParticleEmitter")
			e.Color = ColorSequence.new(C.spark, C.wire)
			e.LightEmission = 1
			e.Size = NumberSequence.new(0.35, 0)
			e.Speed = NumberRange.new(8, 18)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Lifetime = NumberRange.new(0.15, 0.35)
			e.Acceleration = Vector3.new(0, -40, 0)
			e.Rate = 0
			e.Parent = p
			local l = Instance.new("PointLight")
			l.Color = C.spark
			l.Range = 10
			l.Brightness = .3
			l.Enabled = false
			l.Parent = p
			p.Parent = fenceFolder
			sparkPart, sparkEmitter, sparkLight = p, e, l
		end)
	end

	---------------------------------------------------------------------------
	-- Natur
	---------------------------------------------------------------------------

	local rng = Random.new(plotIndex * 97 + 11)

	local function leafColor(tint: number): Color3
		if tint < 0.33 then
			return C.leafDark:Lerp(C.leaf, tint * 3)
		end
		return C.leaf:Lerp(C.leafLight, (tint - 0.33) * 1.5)
	end

	local function palm(parent: Instance, x: number, z: number, size: number, yaw: number, tint: number)
		local gy = ground(x, z)
		local h = (16 + tint*8) * size
		local lean = math.rad(8 + tint * 10)
		local seg = 3
		local pos = Vector3.new(x, gy, z)
		local dirYaw = CFrame.Angles(0, yaw, 0)
		local top = pos
		for i = 1, seg do
			local tilt = lean * (i / seg)
			local segDir = (dirYaw * CFrame.Angles(tilt, 0, 0)).UpVector
			local len = h / seg
			local mid = top + segDir * (len / 2)
			local radius = (1.5 - i * 0.18) * size
			part(parent, Vector3.new(len + 0.4, radius * 2, radius * 2), base * CFrame.lookAt(mid, mid + segDir) * CFrame.Angles(0, math.rad(90), 0), C.palmTrunk, M.SmoothPlastic, {
				name = "Trunk",
				collide = i == 1,
				shadow = true,
			})
			top += segDir * len
		end
		local crown = base * CFrame.new(top) * dirYaw
		local fronds = 6
		local col = leafColor(tint)
		for i = 1, fronds do
			local a = (i / fronds) * math.pi * 2 + tint
			local fl = 9 * size
			part(parent, Vector3.new(3.45 * size, 0.59, fl), crown * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-25 + (i % 2) * 12), 0, 0) * CFrame.new(0, 0, -fl / 2), if i%2 == 0 then col else col:Lerp(C.leafLight,.32), M.SmoothPlastic, {
				name = "Frond",
				shadow = true,
			})
		end
		part(parent, Vector3.new(1.6, 1.6, 1.6) * size, crown * CFrame.new(0.6, -0.8, 0.3), Color3.fromRGB(96, 72, 40), M.SmoothPlastic, {
			name = "Coconuts",
		})
	end

	local function broad(parent: Instance, x: number, z: number, size: number, yaw: number, tint: number)
		local gy = ground(x, z)
		local h = (9 + tint*6) * size
		part(parent, Vector3.new(h, 2.4 * size, 2.4 * size), W(x, gy + h / 2, z) * CFrame.Angles(0, 0, math.rad(90)), C.trunk, M.SmoothPlastic, {
			name = "Trunk",
			collide = true,
			shadow = true,
		})
		local crown = W(x, gy + h + 2.5 * size, z) * CFrame.Angles(0, math.round(yaw*2/math.pi)*math.pi/2, 0)
		place(if tint > .81 then "Bloom" else "Crown", crown, size*1.08, parent, size*(.78+tint*.44))
	end

	local function pine(parent: Instance, x: number, z: number, size: number, yaw: number, tint: number)
		local gy = ground(x, z)
		local h = 6 * size
		part(parent, Vector3.new(h, 1.8 * size, 1.8 * size), W(x, gy + h / 2, z) * CFrame.Angles(0, 0, math.rad(90)), C.trunk, M.SmoothPlastic, {
			name = "Trunk",
			collide = true,
			shadow = true,
		})
		local col = C.leafDark:Lerp(Color3.fromRGB(34, 86, 50), tint)
		for i = 0, 2 do
			local w = (11 - i * 3.2) * size
			local y = gy + h + (i * 5 + 2.5) * size
			part(parent, Vector3.new(w, 5.5 * size, w), W(x, y, z) * CFrame.Angles(0, math.round(yaw*2/math.pi)*math.pi/2, 0) * CFrame.Angles(0, math.rad(45), 0), col, M.SmoothPlastic, {
				name = "Needles",
				shadow = true,
			})
		end
	end

	local function bush(parent: Instance, b: ParkConfig.Plant)
		local gy = ground(b.x, b.z)
		local s = b.size
		if b.tint > .69 then
			local hue = if b.tint > .87 then Color3.fromRGB(255,88,65) else Color3.fromRGB(255,190,35)
			part(parent, Vector3.new(1.4,1.6,1.4)*s, W(b.x, gy+2.9*s,b.z)*CFrame.Angles(.38,b.yaw,.31),hue,M.SmoothPlastic,{name="Blossom"})
		end
		if b.kind == "fern" then
			local col = C.fern:Lerp(C.leafLight, b.tint * 0.6)
			for i = 1, 5 do
				local a = b.yaw + i * (math.pi * 2 / 5)
				part(parent, Vector3.new(1.6 * s, 0.2, 5 * s), W(b.x, gy + 0.6 * s, b.z) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(28), 0, 0) * CFrame.new(0, 0, -2.2 * s), col, M.SmoothPlastic, {
					name = "Fern",
				})
			end
		elseif b.kind == "bush" then
			local col = leafColor(b.tint)
			part(parent, Vector3.new(5, 3.6, 5) * s, W(b.x, gy + 1.2 * s, b.z), col, M.SmoothPlastic, { name = "Bush" })
			part(parent, Vector3.new(3.6, 3, 3.6) * s, W(b.x + 1.8 * s, gy + 1 * s, b.z + 0.8 * s), col:Lerp(C.leafLight, 0.3), M.SmoothPlastic, {
				name = "Bush",
			})
		else
			local col = C.leafLight:Lerp(Color3.fromRGB(150, 190, 70), b.tint)
			for i = 1, 3 do
				local a = b.yaw + i * 2.1
				part(parent, Vector3.new(0.3, 3.4 * s, 1.2 * s), W(b.x, gy + 1.5 * s, b.z) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, math.rad(10 + i * 4)) * CFrame.new(0.5, 0, 0), col, M.SmoothPlastic, {
					name = "Grass",
				})
			end
		end
	end

	local function rock(parent: Instance, r: ParkConfig.Plant)
		local gy = ground(r.x, r.z)
		local s = r.size
		local col = C.rock:Lerp(C.rockDark, r.tint)
		if r.kind == "flat" then
			part(parent, Vector3.new(3.2 * s, 0.9 * s, 2.4 * s), W(r.x, gy + 0.25 * s, r.z) * CFrame.Angles(0.08, r.yaw, -0.06), col, M.Slate, {
				name = "Rock",
				collide = true,
			})
		else
			part(parent, Vector3.new(2.2, 1.8, 2) * s, W(r.x, gy + 0.5 * s, r.z) * CFrame.Angles(0.3, r.yaw, 0.25), col, M.Rock, {
				name = "Rock",
				collide = true,
				shadow = true,
			})
			part(parent, Vector3.new(1.4, 1.2, 1.5) * s, W(r.x + 0.9 * s, gy + 0.3 * s, r.z - 0.6 * s) * CFrame.Angles(-0.2, r.yaw + 1, 0.4), col:Lerp(C.rockDark, 0.4), M.Rock, {
				name = "Rock",
				collide = true,
			})
		end
	end

	local function tree(parent: Instance, t: ParkConfig.Plant)
		if t.kind == "palm" then
			palm(parent, t.x, t.z, t.size, t.yaw, t.tint)
		elseif t.kind == "pine" then
			pine(parent, t.x, t.z, t.size, t.yaw, t.tint)
		else
			broad(parent, t.x, t.z, t.size, t.yaw, t.tint)
		end
	end


	-- Acht-Stud-Raster, gleiche Flächen einer Zeile werden zusammengefasst.
	-- Nur eine dünne, lokale Deckschicht. Terrain, Wasser und Laufwege bleiben
	-- für die Serverphysik, Raycasts und die Dinos unverändert.
	local palette = {
		Turf = Color3.fromRGB(122,192,52), Meadow = Color3.fromRGB(139,201,58),
		Sand = Color3.fromRGB(251,207,122), Lagoon = Color3.fromRGB(19,183,224),
		Shallow = Color3.fromRGB(50,223,217),
	}
	local function tileAt(x: number, z: number): string
		for _, p in land.ponds do
			local d = math.sqrt((x-p.x)^2 + (z-p.z)^2)
			if d < p.r-9 then return "Lagoon" end
			if d < p.r-2 then return "Shallow" end
			if d < p.r+6 then return "Sand" end
		end
		return if math.noise(x/58,z/58,6.5) > .12 then "Meadow" else "Turf"
	end
	local border = half
	local floorY = 0
	add(function()
		-- Glattes Terrain wird in Voxeln gerastert. Die sichtbare Ebene ist
		-- je nach Voxelbelegung nicht exakt die konfigurierte Y-Koordinate.
		floorY = ground(0,84)
	end)
	for z = -border+4,border-4,8 do
		add(function()
			local x = -border+4
			while x < border do
				local kind = tileAt(x,z)
				local start = x
				repeat x += 8 until x >= border or tileAt(x,z) ~= kind
				local water = kind == "Lagoon" or kind == "Shallow"
				local height = floorY + (if water then -.24 else .15)
				local slab = part(natureFolder,Vector3.new(x-start,.8,8),W((x+start)/2-4,height-.4,z),
					(palette :: {[string]: Color3})[kind], M.SmoothPlastic,{name=kind})
				if water then
					slab.Reflectance = .025
				else
					studs(slab,Enum.NormalId.Top,4,if kind == "Sand" then .62 else .67)
				end
			end
		end)
	end

	-- Basaltstufen in der Pufferzone hinter dem Zaun. Der Vorplatz bleibt offen.
	local cliffs: {{model: Model, center: Vector3}} = {}
	local function cliff(cf: CFrame, scale: number, h: number)
		local model = Instance.new("Model")
		model.Name = "Mesa"
		place("Mesa",cf,scale,model,h)
		table.insert(cliffs,{model=model,center=cf.Position})
		model.Parent = natureFolder
	end

	-- Lokale Teile werden unabhängig voneinander ausgeblendet. Vor dieser
	-- Grenze den ganzen Felsen ausblenden, inklusive Grün und Ranken.
	local cliffTimer = 0
	local function updateCliffs(dt: number)
		cliffTimer -= dt
		if cliffTimer > 0 then return end
		cliffTimer = .2
		local camera = Workspace.CurrentCamera
		if not camera or not folder:IsDescendantOf(Workspace) then return end
		local eye = camera.CFrame.Position
		for _,group in cliffs do
			local d = (eye-group.center).Magnitude
			if d > 469 and group.model.Parent then
				group.model.Parent = nil
			elseif d < 452 and group.model.Parent == nil then
				group.model.Parent = natureFolder
			end
		end
	end

	local ridge = Random.new(401)
	for i = -4,4 do
		local x = i * 43
		local h = .94 + .47 * math.sin(i * 1.36 + 1) + ridge:NextNumber(.1,.41)
		local z = -half - ridge:NextNumber(27,35)
		add(function()
			cliff(W(x,0,z),1.17,h)
		end)
	end
	for _, side in {-1,1} do
		for i = -3,3 do
			local x = side * (half + ridge:NextNumber(28,36))
			local h = ridge:NextNumber(.57,1.35) * (1 - .1*i)
			add(function()
				cliff(W(x,0,i*48)*CFrame.Angles(0,-side*math.pi/2,0),1.15,h)
			end)
		end
		add(function()
			local tx = side*36
			local z = half + 11
			palm(natureFolder, tx, z, 1.22, side*1.4, .8)
			broad(natureFolder, tx+side*6,z+4,.63,0,.22)
		end)
	end

	-- Steinplatten machen den auf vier Studs gerasterten Sandweg durchgehend lesbar.
	for _, path in land.paths do
		for i = 1, #path-1 do
			local a, b = path[i], path[i+1]
			local delta = b-a
			local n = math.max(1, math.ceil(delta.Magnitude/6.6))
			local turn = math.atan2(-delta.X, -delta.Y)
			add(function()
				for j = 1,n do
					local pos = a + delta*((j-.5)/n)
					if pos.Y < half-3 then
						local y = ground(pos.X, pos.Y)
						local pathCF = W(pos.X,y-.08,pos.Y)*CFrame.Angles(0,turn + .03*math.sin(8*j),0)
						part(natureFolder, Vector3.new(11.8+.5*math.sin(j),.72,delta.Magnitude/n-.24),
							pathCF, if j%3 == 0 then Color3.fromRGB(239,183,109) else Color3.fromRGB(251,202,133),
							M.SmoothPlastic,{name="Trail"})
					end
				end
			end)
		end
	end

	-- Zwei verschieden hohe Wasserfälle vollständig im gesperrten Seebereich.
	for i,p in land.ponds do
		add(function()
			if i == 1 or i == 4 then
				local scale = p.r / 40
				place("Cascade", W(p.x,floorY-.54,p.z-p.r*.46),scale,natureFolder)
			end
			local count = if S.density < .9 then 7 else 14
			for j = 1,count do
				local a = j*2.4
				local len = p.r*(.21 + .61*(j/count))
				local ripple = part(natureFolder,Vector3.new(1+j%5,.06,.3+.08*(j%3)),
					W(p.x+math.sin(a)*len,floorY-.16,p.z+math.cos(a)*len)*CFrame.Angles(0,.1,0),
					Color3.fromRGB(200,255,247),M.SmoothPlastic,{name="Ripple",transparency=.33})
				ripple.CastShadow = false
			end
			for j=1,5 do
				local theta=j*2.4
				local surf=W(p.x+math.cos(theta)*p.r*.76,floorY-.2,p.z+math.sin(theta)*p.r*.76)
				part(natureFolder,Vector3.new(3.3,.16,3.3),surf*CFrame.Angles(0,theta,0),
					Color3.fromRGB(105,198,56),M.SmoothPlastic,{name="Lily"})
				if j%2==1 then
					part(natureFolder,Vector3.new(1.4,.78,1.4),surf*CFrame.new(0,.41,0)*CFrame.Angles(0,.7,.18),
						Color3.fromRGB(255,92,157),M.SmoothPlastic,{name="Lotus"})
				end
			end
		end)
	end

	local density = math.clamp(S.density, 0.1, 1)
	local function keep(): boolean
		return density >= 1 or rng:NextNumber() < density
	end
	for _, t in land.trees do
		if keep() then
			add(function()
				tree(natureFolder, t)
			end)
		end
	end
	for _, r in land.rocks do
		add(function()
			rock(natureFolder, r)
		end)
	end
	local bushBatch: { ParkConfig.Plant } = {}
	for _, b in land.bushes do
		if keep() then
			table.insert(bushBatch, b)
			if #bushBatch >= 4 then
				local batch = bushBatch
				bushBatch = {}
				add(function()
					for _, item in batch do
						bush(natureFolder, item)
					end
				end)
			end
		end
	end
	if #bushBatch > 0 then
		local batch = bushBatch
		add(function()
			for _, item in batch do
				bush(natureFolder, item)
			end
		end)
	end
	skipAdd = false
	for _, t in if TYC then {} else land.outerTrees do -- 20.12.2026: mit Tycoon pflanzt Kulisse den Wald
		-- 15.12.2026: nicht im grossen Dino-See und seinem Strand (ParkTycoon.bigLake)
		if keep() and math.abs(t.x) < half + 25 and t.z > -half - 25 and not (TYC and TycoonConfig.inBigLake(t.x, t.z, TycoonConfig.bigLake.beach + 5)) then
			add(function()
				tree(natureFolder, t)
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Schritt: bauen und animieren
	---------------------------------------------------------------------------

	local self: any = {}
	self.plotIndex = plotIndex
	self.folder = folder
	local tycoon = if TYC then TycoonScenery.new(plotIndex, folder, opts.isMine, S.density < 0.9) else nil
	-- Weihnachts-Event (21.12.2026): Schnee, Christbaum, Schneemänner und Schneefall kommen und gehen mit "ChristmasActive"
	local winter = SnowPark.active()
	local kulisse = if TYC then KulisseModule.build(plotIndex, folder, S.density < 0.9, winter) else nil
	local snow: any = nil
	local winterTimer = 0
	local function checkWinter(dt: number)
		winterTimer -= dt
		if winterTimer > 0 then
			return
		end
		winterTimer = 1
		local now = SnowPark.active()
		if now ~= winter then
			winter = now
			if kulisse then
				kulisse.destroy()
				kulisse = KulisseModule.build(plotIndex, folder, S.density < 0.9, winter)
			end
		end
		if winter and snow == nil then
			snow = SnowPark.build({
				parent = folder, base = base, y = TycoonConfig.groundY + 0.3, phone = S.density < 0.9, radius = half,
				-- alles auf dem Vorplatz, neben Kauf-Pads, Terminal, Portal, Laternen und Bänken
				trees = { { 48, half + 34, 26 } },
				snowmen = { { -48, half + 38, 150 }, { -21, half + 4.5, 180 }, { 21, half + 4.5, 180 } },
				presents = { { 39.5, half + 39, 2.4 }, { 44, half + 43.5, 1.7 }, { 53, half + 43.5, 2.1 }, { 37.5, half + 34, 1.5 } },
			})
		elseif not winter and snow then
			snow.destroy()
			snow = nil
		end
	end
	local capTimer = 0

	local function animate(dt: number)
		clock += dt
		-- Flackern der Stromleitungen
		for _, w in wires do
			if w.dimUntil > 0 then
				if clock >= w.dimUntil then
					w.dimUntil = 0
					w.part.Color = C.wire
					w.part.Transparency = 0
				end
			elseif math.random() < dt * 0.6 then
				w.dimUntil = clock + 0.04 + math.random() * 0.12
				w.part.Color = C.wireDim
				w.part.Transparency = 0.35
			end
		end
		-- Funken
		if sparkPart and sparkEmitter and sparkLight and #wirePoints > 0 then
			if clock >= nextSpark then
				nextSpark = clock + 0.35 + math.random() * 1.2
				sparkPart.CFrame = wirePoints[math.random(1, #wirePoints)]
				sparkEmitter:Emit(math.random(8, 16))
				sparkLight.Enabled = true
				sparkOffAt = clock + 0.08
			elseif sparkLight.Enabled and clock >= sparkOffAt then
				sparkLight.Enabled = false
			end
		end
		-- Warnleuchten drehen, Antenne blinkt
		for _, b in beacons do
			if b.phase < 0 then
				b.part.Transparency = if (clock % 1.2) < 0.6 then 0 else 0.7
			else
				local p = b.part.Position
				b.part.CFrame = CFrame.new(p) * CFrame.Angles(0, clock * 4 + b.phase, 0)
			end
		end
		-- Schild "Dinos ausstellen" über dem Terminal wippt
		if pressSign then
			pressSign.StudsOffsetWorldSpace = Vector3.new(0, 17.2 + 0.4 * math.sin(clock * 3), 0)
		end
		-- Strudel dreht sich
		if swirl and swirlBase then
			swirl.CFrame = swirlBase * CFrame.Angles(clock * 1.5, 0, 0)
		end
		for _, sp in spinners do
			sp.part.CFrame = sp.base * CFrame.Angles(0, 0, clock * sp.speed)
		end
	end

	function self.step(dt: number, focus: Vector3?)
		if not alive then
			return
		end
		if queuePos <= #queue then
			local t0 = os.clock()
			repeat
				local fn = queue[queuePos]
				queuePos += 1
				local ok, err = pcall(fn)
				if not ok then
					warn(`[ParkController] Kulisse Park {plotIndex}: {err}`)
				end
			until queuePos > #queue or os.clock() - t0 >= S.sceneryBudget
			if queuePos > #queue then
				table.clear(queue)
				queuePos = 1
			end
		end
		checkWinter(dt)
		if snow then
			snow.step(dt)
		end
		if focus then
			updateCliffs(dt)
			local d = (focus - base.Position).Magnitude
			if d < ParkConfig.size then
				animate(dt)
			end
		end
		-- Auto-Öffnen am eigenen Terminal: beim Betreten des kleinen Radius einmal öffnen, erst nach dem
		-- Verlassen (leave) wieder. Wer schon im Radius steht, wenn der Park gebaut wird, löst nichts aus.
		-- Durch das Rückkehr-Portal laufen (21.12.2026): erst scharf, wenn man einmal ausserhalb war; höchstens alle 3 s.
		if portalCF and focus then
			local character = Players.LocalPlayer.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local rel = portalCF:PointToObjectSpace(root.Position)
				local ax, az = math.abs(rel.X), math.abs(rel.Z)
				if ax > 7 or az > 7 then
					portalArmed = true
				elseif portalArmed and ax < 4.6 and az < 1.8 and rel.Y > -2 and rel.Y < 12 and os.clock() >= portalNext then
					portalArmed = false
					portalNext = os.clock() + 3
					task.spawn(opts.onReturn)
				end
			end
		end
		local tAnchor = terminalAnchor
		local auto = (ParkConfig :: any).terminalAutoOpen
		if opts.isMine and tAnchor and tAnchor.Parent and auto then
			local character = Players.LocalPlayer.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local delta = tAnchor.WorldPosition - root.Position
				local flat = Vector3.new(delta.X, 0, delta.Z).Magnitude
				if flat <= auto.enter then
					if terminalArmed == true then
						terminalArmed = false
						task.spawn(opts.onTerminal)
					elseif terminalArmed == nil then
						terminalArmed = false
					end
				elseif flat >= auto.leave then
					terminalArmed = true
				elseif terminalArmed == nil then
					terminalArmed = false
				end
			end
		end
		if tycoon then
			tycoon.step(dt, focus ~= nil and (focus - base.Position).Magnitude < ParkConfig.size * 1.2)
			capTimer -= dt
			if capTimer <= 0 then
				capTimer = 1
				if countLabel and pendingCount then
					countLabel.Text = `{pendingCount} / {capText()}`
				end
			end
		end
	end

	function self.setDisplayCount(count: number)
		pendingCount = count
		if countLabel then
			countLabel.Text = `{count} / {capText()}`
		end
	end

	function self.isBuilt(): boolean
		return queuePos > #queue
	end

	function self.destroy()
		alive = false
		if tycoon then
			tycoon.destroy()
		end
		if kulisse then
			kulisse.destroy()
		end
		if snow then
			snow.destroy()
			snow = nil
		end
		table.clear(queue)
		for _,group in cliffs do
			group.model:Destroy()
		end
		table.clear(cliffs)
		folder:Destroy()
	end

	return self :: Scenery
end

return Scenery
