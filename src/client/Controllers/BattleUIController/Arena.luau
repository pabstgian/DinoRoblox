--!strict
--[[
	BattleUIController/Arena.luau – die 3D-Arena der Kampf-Ansicht (nur Client, nur Anzeige, Agent 26).

	Jeder Client baut seine Arena selbst (lokale Teile in workspace, Ordner "BattleArena"), weit weg
	von der Lobby (Settings.arena.origin). Die Kamera wird für die Dauer des Kampfes "Scriptable".

	- Plattform und Deko je Arena-Typ ("Land", "Wasser", "Luft").
	- Je Einheit (Spieler/Bot/Boss) steht ihr aktiver Dino als DinoBuilder-Modell auf dem Feld.
	  Eigene Seite links, Gegner rechts. Boss-Raid: die Spieler stehen in Reihen hintereinander.
	- Animationen: Shared.Animations (Agent 34) über Anim.luau. Zusätzlich bewegt die Arena das
	  Wurzelteil (Ausfallschritt, Rückstoss, Umfallen …). Fehlt Shared.Animations, sind diese
	  Bewegungen der Ersatz (einfache Tweens am Wurzelteil, kein Motor6D nötig).
	- Effekte aus Klötzen (Treffer-Splitter, Schockwelle, Staub, Knochen-Feuerwerk, Meteor, Krone).
	- screenPoint(ref) rechnet die Kopfposition eines Dinos in Bildschirm-Koordinaten um
	  (für Schadenszahlen; die ScreenGui hat IgnoreGuiInset = true).

	STUDIO-TEST: Kamera-Abstand/Blickwinkel, Grössen der Modelle, Effekt-Grössen.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local TrainerRig = require(script.Parent:WaitForChild("TrainerRig") :: ModuleScript)
local Look = require(script.Parent:WaitForChild("BattleLook") :: ModuleScript)
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)
local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)
local Anim = require(script.Parent:WaitForChild("Anim") :: ModuleScript)
local ChristmasDecor = require(game:GetService("ReplicatedStorage").Shared.Modules.ChristmasDecor) :: any
-- Politur 14.12.2026: Angriffs-Uhr (Zeitlupe/Pause im Angriffs-Labor; im Spiel Tempo 1) für Bewegung und Wackeln
local FxClock = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Animations"):WaitForChild("Clock") :: ModuleScript
) :: any
-- Angriffsanimationen 11.12.2026: Effekte der Angriffe (fehlt das Modul, laufen die Kämpfe ohne sie)
local okAttackFx, AttackFx = pcall(require, script.Parent:WaitForChild("AttackFx", 5) :: ModuleScript)
if not okAttackFx then
	warn(`[BattleUI] AttackFx fehlt: {tostring(AttackFx)}`)
	AttackFx = nil
end

local DinoBuilder = Util.loadShared("Modules", "DinoBuilder")
local Config = Util.Config

local A: any = Settings.arena
local C = Settings.colors

type MotionFn = (number) -> CFrame

type Actor = {
	ref: number,
	side: number,
	dinoIndex: number,
	model: Model,
	root: BasePart,
	basePivot: CFrame,
	size: Vector3,
	motion: { fn: MotionFn, start: number, duration: number, hold: boolean }?,
	holdOffset: CFrame,
	highlight: Highlight,
	flashUntil: number,
	flashSeconds: number,
	flashColor: Color3,
	glowColor: Color3?,
	warnUntil: number,
	phase: number,
	providerIdle: boolean,
	rainbow: boolean,
	rainbowAcc: number,
	dying: boolean,
	dirty: boolean,
}

local Arena = {}
Arena.__index = Arena

---------------------------------------------------------------------------
-- Teile
---------------------------------------------------------------------------

local function newPart(props: { [string]: any }): BasePart
	local merged: { [string]: any } = {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}
	for key, value in props do
		merged[key] = value
	end
	local className: string = merged.ClassName or "Part"
	merged.ClassName = nil
	return Util.create(className, merged)
end

local function sine(t: number): number
	return math.sin(math.pi * t)
end

local function easeOut(t: number): number
	return 1 - (1 - t) * (1 - t)
end

---------------------------------------------------------------------------
-- Deko
---------------------------------------------------------------------------

local function buildRock(folder: Instance, rng: Random, position: Vector3, color: Color3)
	local size = Vector3.new(rng:NextNumber(3, 8), rng:NextNumber(2, 6), rng:NextNumber(3, 7))
	newPart({
		Name = "Rock",
		Size = size,
		CFrame = CFrame.new(position + Vector3.new(0, size.Y * 0.45, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
		Color = color,
		Material = Enum.Material.Slate,
		Parent = folder,
	})
end

local function buildPlant(folder: Instance, rng: Random, position: Vector3, style: any, arenaType: string)
	local height = rng:NextNumber(7, 14)
	if arenaType == "Luft" then
		-- Kristall-Säulen statt Bäumen
		local width = rng:NextNumber(1.5, 3)
		newPart({
			Name = "Crystal",
			Size = Vector3.new(width, height, width),
			CFrame = CFrame.new(position + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.15, 0.15)),
			Color = style.plant,
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			Parent = folder,
		})
		return
	end
	newPart({
		Name = "Trunk",
		Size = Vector3.new(1.6, height, 1.6),
		CFrame = CFrame.new(position + Vector3.new(0, height * 0.5, 0)),
		Color = style.plantTrunk,
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	local crown = rng:NextNumber(5, 9)
	local crownHeight = if arenaType == "Wasser" then 1.2 else crown * 0.8
	newPart({
		Name = "Crown",
		Size = Vector3.new(crown, crownHeight, crown),
		CFrame = CFrame.new(position + Vector3.new(0, height + crownHeight * 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
		Color = style.plant,
		Material = Enum.Material.Grass,
		Parent = folder,
	})
end

local function buildScenery(folder: Instance, origin: Vector3, arenaType: string)
	local style = A.styles[arenaType] or A.styles.Land
	local size: Vector3 = A.platformSize
	local rng = Random.new(20261207)

	newPart({
		Name = "Ground",
		Size = size,
		CFrame = CFrame.new(origin - Vector3.new(0, size.Y * 0.5, 0)),
		Color = style.ground,
		Material = style.groundMaterial,
		Parent = folder,
	})
	newPart({
		Name = "Base",
		Size = Vector3.new(size.X - 8, 16, size.Z - 8),
		CFrame = CFrame.new(origin - Vector3.new(0, size.Y + 8, 0)),
		Color = style.side,
		Material = Enum.Material.Slate,
		Parent = folder,
	})

	if arenaType == "Wasser" then
		newPart({
			Name = "Water",
			Size = Vector3.new(size.X * 5, 1, size.Z * 6),
			CFrame = CFrame.new(origin - Vector3.new(0, 2.2, 0)),
			Color = style.water,
			Transparency = 0.2,
			Reflectance = 0.15,
			Parent = folder,
		})
	elseif arenaType == "Luft" then
		for _ = 1, 16 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local radius = rng:NextNumber(size.X * 0.55, size.X * 1.3)
			local center = origin + Vector3.new(math.cos(angle) * radius, rng:NextNumber(-40, 6), math.sin(angle) * radius * 0.7)
			for _ = 1, rng:NextInteger(2, 4) do
				newPart({
					Name = "Cloud",
					Size = Vector3.new(rng:NextNumber(8, 20), rng:NextNumber(3, 7), rng:NextNumber(8, 16)),
					CFrame = CFrame.new(center + Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-2, 2), rng:NextNumber(-5, 5))),
					Color = style.cloud,
					Transparency = 0.08,
					Parent = folder,
				})
			end
		end
	end

	-- Hinterer Rand (vor der Kamera bleibt alles frei).
	local halfX = size.X * 0.5
	local halfZ = size.Z * 0.5
	for _ = 1, 16 do
		local position = origin + Vector3.new(rng:NextNumber(-halfX + 6, halfX - 6), 0, rng:NextNumber(-halfZ + 3, -halfZ + 24))
		if rng:NextNumber() < 0.45 then
			buildRock(folder, rng, position, style.rock)
		else
			buildPlant(folder, rng, position, style, arenaType)
		end
	end
	-- Seitenränder
	for _, sign in { -1, 1 } do
		for _ = 1, 4 do
			local position = origin + Vector3.new(sign * rng:NextNumber(halfX - 16, halfX - 4), 0, rng:NextNumber(-halfZ + 10, halfZ * 0.2))
			if rng:NextNumber() < 0.5 then
				buildRock(folder, rng, position, style.rock)
			else
				buildPlant(folder, rng, position, style, arenaType)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Bewegungen (am Wurzelteil, relativ zur Grundstellung; vorne = -Z)
---------------------------------------------------------------------------

--- Rückgabe: (Dauer, Funktion t -> Versatz, halten?) oder nil.
local function makeMotion(name: string, actor: Actor, providerPlayed: boolean): (number?, MotionFn?, boolean)
	local size = actor.size
	local length = size.Z
	local height = size.Y
	local width = size.X
	local reach = math.min(length * 0.22, A.gap * 0.45)
	if name == "Attack" then
		return 0.32, function(t: number): CFrame
			return CFrame.new(0, 0, -sine(t) * reach)
		end, false
	elseif name == "Special" then
		return 0.6, function(t: number): CFrame
			return CFrame.new(0, sine(t) * height * 0.22, -sine(t) * reach * 1.5)
		end, false
	elseif name == "SuperWindup" then
		local duration: number = Config.Battle.super.windupSeconds
		return duration, function(t: number): CFrame
			local rise = easeOut(math.min(t * 1.4, 1)) * height * 0.12
			local shake = math.sin(t * 90) * 0.12 * t
			return CFrame.new(shake, rise, length * 0.06 * t) * CFrame.Angles(0.12 * t, 0, 0)
		end, false
	elseif name == "SuperHit" then
		return 0.55, function(t: number): CFrame
			return CFrame.new(0, sine(t) * height * 0.15, -sine(t) * math.min(length * 0.4, A.gap * 0.8))
		end, false
	elseif name == "Dodge" then
		-- Angriffsanimationen 11.12.2026: Ausweichen = Seitschritt mit leichter Neigung
		return 0.36, function(t: number): CFrame
			local k = sine(t)
			return CFrame.new(k * width * 0.45, k * height * 0.05, k * 0.4) * CFrame.Angles(0, 0, -k * 0.12)
		end, false
	elseif name == "Hit" then
		return 0.28, function(t: number): CFrame
			local k = sine(t)
			if providerPlayed then
				return CFrame.new(0, 0, k * 0.7)
			end
			return CFrame.new(0, 0, k * 0.9) * CFrame.Angles(-k * 0.1, 0, k * 0.05)
		end, false
	elseif name == "KO" then
		if providerPlayed then
			return 0.7, function(t: number): CFrame
				return CFrame.new(0, -t * height * 0.06, 0)
			end, true
		end
		return 0.75, function(t: number): CFrame
			local angle = easeOut(t) * math.pi * 0.5
			return CFrame.new(0, math.sin(angle) * width * 0.5, 0) * CFrame.Angles(0, 0, angle)
		end, true
	elseif name == "Enter" then
		return 0.4, function(t: number): CFrame
			return CFrame.new(0, (1 - easeOut(t)) * 5, 0)
		end, false
	elseif name == "Roar" then
		if providerPlayed then
			return nil, nil, false
		end
		return 0.9, function(t: number): CFrame
			return CFrame.Angles(sine(t) * 0.22, 0, 0)
		end, false
	elseif name == "Victory" then
		local hop = if providerPlayed then height * 0.08 else height * 0.25
		return 2.4, function(t: number): CFrame
			return CFrame.new(0, math.abs(math.sin(3 * math.pi * t)) * hop, 0)
		end, false
	elseif name == "Dance" then
		return 2.6, function(t: number): CFrame
			return CFrame.new(0, math.abs(math.sin(4 * math.pi * t)) * height * 0.15, 0)
				* CFrame.Angles(0, math.sin(4 * math.pi * t) * 0.7, 0)
		end, false
	elseif name == "Sink" then
		local base = actor.holdOffset
		return 0.7, function(t: number): CFrame
			return CFrame.new(0, -t * height * 1.15, 0) * base
		end, true
	end
	return nil, nil, false
end

--- Name der Animation in Shared.Animations (nil = nur Bewegung am Wurzelteil).
local PROVIDER_NAMES: { [string]: string } = {
	Attack = "Attack",
	Special = "Special",
	SuperWindup = "Super",
	Hit = "Hit",
	KO = "KO",
	Roar = "Roar",
	Victory = "Victory",
	Dance = "Victory",
}

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

--[[
	params = { arenaType: string, yourSide: number, yourRef: number?, lowQuality: boolean }
]]
--- Private Arena bereitstellen (13.12.2026). false = keine Kopie möglich.
function Arena:_ensurePrivate(age: string?): boolean
	local ok, result = pcall(function()
		local PrivateArena = require(script.Parent:WaitForChild("PrivateArena", 5) :: ModuleScript) :: any
		return PrivateArena.ensure(age)
	end)
	if not ok then
		warn(`[BattleUI] Private Arena: {tostring(result)}`)
		return false
	end
	return result == true
end

function Arena.new(params: { [string]: any }): any
	local self: any = setmetatable({}, Arena)
	-- P2-UI Kampf 09.12.2026: Ort über Settings.arenaOrigin (Umzug in die Map-Arena = nur Map.arena.useForBattles).
	-- Zuschauen 10.12.2026: dazu der Platz (params.stage) in der Arena.
	self.origin = Settings.arenaOrigin(params.age, params.stage, params.private == true)
	-- 13.12.2026: private Arena (Trainer, Bosse, Raids, ...): lokale Kopie der Hauptarena bereitstellen. Fehlt die
	-- Hauptarena, läuft der Kampf am normalen Platz (nur ohne Zuschauer).
	if params.private == true and not self:_ensurePrivate(params.age) then
		self.origin = Settings.arenaOrigin(params.age, params.stage)
	end
	-- Zuschauen 10.12.2026: spectator = true baut nur Dinos und Avatare, die Kamera bleibt beim Spieler.
	self.spectator = params.spectator == true
	self.avatars = {} :: { [number]: any }
	self.avatarSpecs = {} :: { [number]: any }
	self.zoomUntil = 0
	self.zoomRef = nil :: number?
	self.zoomFov = A.cameraFov
	self.yourSide = params.yourSide or 1
	self.yourRef = params.yourRef
	self.lowQuality = params.lowQuality == true
	self.detail = if self.lowQuality then A.detailMobile else A.detail
	self.actors = {} :: { [number]: Actor }
	self.dyingActors = {} :: { Actor }
	self.lanes = {} :: { [number]: { index: number, count: number } }
	self.bin = Util.newBin()
	self.destroyed = false
	self.shakeUntil = 0
	self.shakeMag = 0
	self.lastViewport = Vector2.zero
	-- Angriffsanimationen 11.12.2026: Arena-Typ (Effekte passen sich an) und Angriffs-Effekte
	self.arenaType = params.arenaType or "Land"
	self.fx = if AttackFx then AttackFx.new(self) else nil

	local folder = Instance.new("Folder")
	folder.Name = if self.spectator then "SpectateArena" else "BattleArena"
	folder.Parent = Workspace
	self.folder = folder
	-- In der Map-Arena (Map.arena.useForBattles) stehen Boden und Kulisse schon. STUDIO-TEST beim Umzug.
	if not Settings.useMapArena() and not self.spectator then
		buildScenery(folder, self.origin, params.arenaType or "Land")
	end

	if not self.spectator then
		Look.arena(folder, params.age, params.private, self.bin)
		self:_collectScenery(params.age)
	end
	local camera = Workspace.CurrentCamera
	self.camera = camera
	if not self.spectator then
		self.savedCameraType = camera.CameraType
		self.savedFov = camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = A.cameraFov
	end
	self:_fitCamera()
	self.cameraCurrent = self.cameraTarget
	if not self.spectator then
		camera.CFrame = self.cameraTarget
	end

	self.bin.add(RunService.RenderStepped:Connect(function(dt: number)
		self:_update(dt)
	end))
	return self
end

--[[
	Reihen (nur Boss-Raid wichtig): eigene Einheit vorne, die anderen nach Platz dahinter.
	units = Liste von { ref, side, slot, isYou }.
]]
function Arena:setUnits(units: { any })
	local bySide: { [number]: { any } } = { [1] = {}, [2] = {} }
	for _, unit in units do
		-- Select the sculpt before spawning any allies, independent of unit order.
		local dino = unit.dinos and unit.dinos[unit.active or 1]
		local id = dino and type(dino.boss) == "table" and dino.boss.id
		if id == "CinderKing" or id == "Frostveil" or id == "Stormhorn" or id == "SantaClausRex" then
			self.raidBossRef = unit.ref
		end
		local list = bySide[unit.side]
		if list ~= nil then
			table.insert(list, unit)
		end
	end
	for _, list in bySide do
		table.sort(list, function(a: any, b: any): boolean
			if a.isYou ~= b.isYou then
				return a.isYou == true
			end
			return a.slot < b.slot
		end)
		for index, unit in list do
			self.lanes[unit.ref] = { index = index, count = #list }
		end
	end
end

function Arena:_slotCFrame(ref: number, side: number, size: Vector3): CFrame
	local own = side == self.yourSide
	local dir = if own then -1 else 1
	local lane = self.lanes[ref] or { index = 1, count = 1 }
	local x = dir * (A.gap * 0.5 + size.Z * 0.5)
	local z = ((lane.count - 1) * 0.5 - (lane.index - 1)) * (if self.raidBossRef then 20 else A.laneSpacing)
	local position = self.origin + Vector3.new(x, 0, z)
	return CFrame.lookAt(position, position + Vector3.new(-dir, 0, 0))
end

--[[
	Stellt einen Dino aufs Feld (ersetzt den bisherigen dieser Einheit sofort).
	dino = Eintrag aus der Start-Nachricht { id, variant, level, rarity, fossil?, boss? }.
	Fehler-Runde B (07.12.2026): fossil = 5 % grösser, Grössenschild über dem Kopf (A.nameplate), und der
	eigene Dino trägt die Attribute OwnerUserId/LiveGrowth/ScaleMin/ScaleMax: GrowthController lässt ihn
	nach dem Kampf beim Level-Up sanft wachsen.
]]
function Arena:spawn(ref: number, side: number, dino: any, dinoIndex: number)
	if self.destroyed or type(dino) ~= "table" or type(dino.id) ~= "string" then
		return
	end
	self:remove(ref)

	local isBoss = type(dino.boss) == "table"
	local fossil = dino.fossil == true
	local scale = 1
	if isBoss then
		scale = math.min(tonumber(dino.boss.modelScale) or A.bossScaleMax, A.bossScaleMax)
	else
		local ok, value = pcall(DinoBuilder.scaleFor, dino.level, dino.rarity, dino.id, fossil)
		scale = math.clamp(if ok and type(value) == "number" then value else 1, A.scaleMin, A.scaleMax)
	end
	local isYours = self.yourRef ~= nil and ref == self.yourRef and not isBoss
	local ok, built
	if self.raidBossRef == ref and isBoss then
		local Boss = require(script.Parent.Parent.Parent.Raids.Boss)
		ok, built = pcall(Boss.build, dino.boss.id, 76)
	else
		ok, built = pcall(DinoBuilder.build, dino.id, {
			variant = if type(dino.variant) == "string" then dino.variant else "None",
			scale = scale,
			level = if type(dino.level) == "number" then dino.level else nil,
			rarity = if type(dino.rarity) == "string" then dino.rarity else nil,
			fossil = fossil,
			ownerUserId = if isYours then Players.LocalPlayer.UserId else nil,
			nameplate = A.nameplate ~= false,
			detail = self.detail,
			animated = true,
			anchored = true,
			castShadow = not self.lowQuality,
		})
	end
	if not ok or typeof(built) ~= "Instance" then
		warn(`[BattleUI] Modell für {tostring(dino.id)} konnte nicht gebaut werden: {tostring(built)}`)
		return
	end
	local model: Model = built
	local lower, upper = A.scaleMin, A.scaleMax
	if self.raidBossRef and not isBoss then
		-- Read the built geometry so replacements and wide-winged species also
		-- stay inside their lanes. Keep these bounds for post-fight growth.
		local size = model:GetExtentsSize()
		local largest = math.max(size.X, size.Y, size.Z, 0.1)
		upper = scale * math.min(32 / largest, 16 / math.max(size.X, 0.1), 23 / math.max(size.Y, 0.1))
		lower = math.min(upper, scale * 21 / largest)
		local fit = math.clamp(scale, lower, upper)
		if math.abs(fit - scale) > 0.001 then
			DinoBuilder.setScale(model, fit)
		end
	end
	if isYours then
		-- Live-Wachstum nach dem Kampf (GrowthController, Leveling.XpGained/LevelUp)
		model:SetAttribute("LiveGrowth", true)
		model:SetAttribute("ScaleMin", lower)
		model:SetAttribute("ScaleMax", upper)
	end
	local root = model.PrimaryPart
	if root == nil then
		model:Destroy()
		return
	end
	local size = model:GetExtentsSize()
	model:PivotTo(self:_slotCFrame(ref, side, size))
	model.Parent = self.folder
	if not isBoss then
		-- 21.12.2026: Weihnachts-Schmuck, zählt nicht zur Grösse. Kein Schlitten im Kampf.
		ChristmasDecor.apply(model, { lite = self.lowQuality, noSleigh = true })
	end

	local highlight: Highlight = Util.create("Highlight", {
		Adornee = model,
		Enabled = false,
		DepthMode = Enum.HighlightDepthMode.Occluded,
		FillTransparency = 1,
		OutlineTransparency = 1,
		Parent = model,
	})

	local actor: Actor = {
		ref = ref,
		side = side,
		dinoIndex = dinoIndex,
		model = model,
		root = root,
		basePivot = root.CFrame,
		size = size,
		motion = nil,
		holdOffset = CFrame.identity,
		highlight = highlight,
		flashUntil = 0,
		flashSeconds = 0.2,
		flashColor = C.text,
		glowColor = nil,
		warnUntil = 0,
		phase = math.random() * math.pi * 2,
		providerIdle = false,
		rainbow = dino.variant == "Rainbow",
		rainbowAcc = 0,
		dying = false,
		dirty = true,
	}
	(actor :: any).isBoss = isBoss -- Angriffsanimationen: Bosse spielen die oberste Stufe
	self.actors[ref] = actor
	if not self.spectator then
		local data: any = actor
		data.footprint = Look.fighter(model, size, self.lowQuality)
	end
	actor.providerIdle = Anim.play(model, "Idle")
	self:play(ref, "Enter")
	self:_placeAvatar(ref)
	self:_fitCamera()
end

---------------------------------------------------------------------------
-- Avatare hinter den Dinos (P2-UI Kampf 09.12.2026)
---------------------------------------------------------------------------

--- Klötzchen-Figur für Bots (kein Asset nötig). spec = { name, boss? }. Outfit: Settings.outfitOf.
local function buildBlockAvatar(spec: any): Model
	local K = Settings.kampf.avatar
	local outfit = Settings.outfitOf(spec.name)
	local skin, shirt, pants = outfit.skin, outfit.shirt, outfit.pants
	local model = Instance.new("Model")
	model.Name = "Avatar"
	local function block(name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material?): BasePart
		local part = newPart({
			Name = name,
			Size = size,
			CFrame = CFrame.new(offset),
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
		})
		part.Parent = model
		return part
	end
	local root = block("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
	root.Transparency = 1
	model.PrimaryPart = root
	block("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), pants)
	block("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), pants)
	block("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
	block("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), skin)
	block("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), skin)
	block("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), skin)
	-- Augen (kleine dunkle Klötzchen vorne, -Z ist vorne)
	block("EyeL", Vector3.new(0.18, 0.22, 0.05), Vector3.new(-0.24, 4.7, -0.61), K.eyes)
	block("EyeR", Vector3.new(0.18, 0.22, 0.05), Vector3.new(0.24, 4.7, -0.61), K.eyes)
	if spec.boss == true then
		-- Boss: Krone (gold, leuchtet leicht)
		block("Crown", Vector3.new(1.3, 0.35, 1.3), Vector3.new(0, 5.38, 0), K.crown, Enum.Material.Neon)
		for i = -1, 1 do
			block("CrownTip", Vector3.new(0.3, 0.4, 0.3), Vector3.new(i * 0.45, 5.72, -0.5), K.crown, Enum.Material.Neon)
		end
	elseif outfit.cap then
		-- Mütze bei etwa jeder dritten Figur
		block("Cap", Vector3.new(1.3, 0.35, 1.3), Vector3.new(0, 5.35, 0), outfit.capColor)
		block("Brim", Vector3.new(1.3, 0.12, 0.6), Vector3.new(0, 5.2, -0.85), outfit.capColor)
	end
	return model
end

--- Kopie des Roblox-Charakters eines Spielers auf diesem Server (oder nil). STUDIO-TEST: Kleidung, Zubehör.
local function cloneCharacter(userId: number): Model?
	local player = Players:GetPlayerByUserId(userId)
	local character = if player ~= nil then player.Character else nil
	if character == nil then
		return nil
	end
	local ok, clone = pcall(function(): Model?
		local wasArchivable = character.Archivable
		character.Archivable = true
		local copy = character:Clone()
		character.Archivable = wasArchivable
		return copy
	end)
	if not ok or clone == nil then
		return nil
	end
	local model = clone :: Model
	for _, item in model:GetDescendants() do
		if item:IsA("BaseScript") or item:IsA("ForceField") or item:IsA("Sound") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.PlatformStand = true
	end
	if model.PrimaryPart == nil then
		model.PrimaryPart = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	if model.PrimaryPart == nil then
		model:Destroy()
		return nil
	end
	return model
end

--[[
	Avatare der Einheiten. specs = { { ref, side, userId?, name, boss? } }. Echte Spieler auf diesem Server:
	Kopie ihres Charakters; Trainer: R15, Bots: Klötzchen-Figur mit Outfit nach Name (immer gleich).
]]
function Arena:setAvatars(specs: { any })
	if A.avatars == false then
		return
	end
	for _, spec in specs do
		if type(spec) == "table" and type(spec.ref) == "number" then
			self.avatarSpecs[spec.ref] = spec
			if spec.trainerId then
				TrainerRig.whenReady(self.folder, function()
					if self.destroyed then return end
					self:_placeAvatar(spec.ref)
					self:_fitCamera()
				end, spec.trainerId)
			else
				self:_placeAvatar(spec.ref)
			end
		end
	end
	self:_fitCamera()
end

function Arena:_placeAvatar(ref: number)
	local spec = self.avatarSpecs[ref]
	if spec == nil or self.destroyed or ref == self.raidBossRef then
		return
	end
	local avatar = self.avatars[ref]
	if avatar == nil then
		local model: Model? = nil
		if spec.trainerId then
			model = TrainerRig.build(spec.trainerId)
			if not model then return end
		elseif type(spec.userId) == "number" and spec.userId > 0 then
			model = cloneCharacter(spec.userId)
		end
		if model == nil then
			model = buildBlockAvatar(spec)
		end
		local built = model :: Model
		built.Name = "Avatar_" .. tostring(ref)
		local extents = built:GetExtentsSize()
		local scale = A.avatarHeight * (if spec.boss == true then 1.25 else 1) / math.max(tonumber(built:GetAttribute("BodyHeight")) or extents.Y, 0.1) -- Flügel und Hörner zählen nicht
		pcall(function()
			built:ScaleTo(built:GetScale() * scale)
		end)
		built.Parent = self.folder
		avatar = { model = built, height = if built:GetAttribute("BodyHeight") then extents.Y * scale else built:GetExtentsSize().Y }
		if spec.trainerId then
			avatar.pose = TrainerRig.animator(built, spec.trainerId)
			local foot = built:FindFirstChild("LeftFoot") :: BasePart
			avatar.floor = built:GetPivot().Y - foot.Position.Y + foot.Size.Y * 0.5
		end
		self.avatars[ref] = avatar
	end
	-- hinter dem Dino (weg vom Gegner) und zur Seite; im Boss-Raid (mehrere Reihen) nur nach hinten
	local own = spec.side == self.yourSide
	local dir = if own then -1 else 1
	local lane = self.lanes[ref] or { index = 1, count = 1 }
	local actor = self.actors[ref]
	local length = if actor ~= nil then actor.size.Z else 8
	local x = dir * (A.gap * 0.5 + length * (1 + A.avatarBack))
	local z = ((lane.count - 1) * 0.5 - (lane.index - 1)) * (if self.raidBossRef then 20 else A.laneSpacing)
	if lane.count <= 1 then
		z += (if own then -1 else 1) * A.avatarSide
	end
	local position = self.origin + Vector3.new(x, avatar.floor or avatar.height * 0.5, z)
	local target = self.origin + Vector3.new(-dir * 10, avatar.floor or avatar.height * 0.5, z * 0.5)
	avatar.model:PivotTo(CFrame.lookAt(position, target))
end

--[[
	Zoom bei Spezial oder Super: Sichtwinkel kurz enger und Blickpunkt ein Stück zum Angreifer (Kamera fährt
	weich hin und zurück). STUDIO-TEST: Stärke und Dauer.
]]
function Arena:zoom(ref: number, isSuper: boolean)
	self.zoomRef = ref
	self.zoomFov = if isSuper then A.zoomFovSuper else A.zoomFovSpecial
	self.zoomUntil = os.clock() + A.zoomSeconds * (if isSuper then 1.4 else 1)
end

--- Hat diese Einheit gerade genau diesen Dino auf dem Feld?
function Arena:hasActor(ref: number, dinoIndex: number?): boolean
	local actor = self.actors[ref]
	return actor ~= nil and (dinoIndex == nil or actor.dinoIndex == dinoIndex)
end

--- Entfernt das Modell einer Einheit sofort.
function Arena:remove(ref: number)
	local actor = self.actors[ref]
	if actor == nil then
		return
	end
	self.actors[ref] = nil
	if self.fx then
		pcall(self.fx.cancel, self.fx, ref)
	end
	pcall(Anim.stop, actor.model, nil)
	actor.model:Destroy()
end

--- K.O.: Umfallen, kurz liegen bleiben, versinken. Ein neuer Dino derselben Einheit kann sofort kommen.
function Arena:knockOut(ref: number)
	local actor = self.actors[ref]
	if actor == nil then
		return
	end
	self.actors[ref] = nil
	if self.fx then
		pcall(self.fx.cancel, self.fx, ref) -- Angriffsanimationen: eigener Angriff bricht sauber ab
	end
	actor.dying = true
	pcall(DinoBuilder.setNameplate, actor.model, false)
	actor.glowColor = nil
	actor.warnUntil = 0
	table.insert(self.dyingActors, actor)
	self:_playOn(actor, "KO")
	local bossFall = self.raidBossRef == ref
	task.delay(if bossFall then math.max(1.5, A.koLingerSeconds) else A.koLingerSeconds, function()
		if self.destroyed then
			return
		end
		self:_playOn(actor, "Sink")
		task.delay(0.75, function()
			local index = table.find(self.dyingActors, actor)
			if index ~= nil then
				table.remove(self.dyingActors, index)
			end
			pcall(Anim.stop, actor.model, nil)
			actor.model:Destroy()
			if bossFall and not self.destroyed then self:_fitCamera() end
		end)
	end)
	if not bossFall then self:_fitCamera() end
end

---------------------------------------------------------------------------
-- Animationen und Hervorhebung
---------------------------------------------------------------------------

function Arena:_playOn(actor: Actor, name: string)
	local providerName = PROVIDER_NAMES[name]
	local providerPlayed = false
	if providerName ~= nil then
		providerPlayed = Anim.play(actor.model, providerName)
	end
	local duration, fn, hold = makeMotion(name, actor, providerPlayed)
	if duration ~= nil and fn ~= nil then
		actor.motion = { fn = fn, start = FxClock.now(), duration = duration, hold = hold }
		actor.dirty = true
	end
end

--- Spielt eine Animation auf dem Feld-Dino einer Einheit ("Attack", "Special", "SuperWindup",
--- "SuperHit", "Hit", "Roar", "Victory", "Dance", "Enter").
function Arena:play(ref: number, name: string)
	local actor = self.actors[ref]
	if actor == nil or actor.dying then
		return
	end
	self:_playOn(actor, name)
end

--[[
	Angriffsanimationen 11.12.2026: Angriff mit Spur ("Attack" = Normalangriff, "Special" = Bubble, "Super").
	opts = { impactTime?, onMarker? }. Rückgabe: Spur aus Shared.Animations (Marker "Impact", "Impact2" …) oder nil
	(kein Modell / kein Modul: dann die einfache Bewegung am Wurzelteil wie bisher). Mit Spur macht das Wurzelteil
	einen Ausfallschritt, der genau auf den Einschlag-Markern sitzt.
]]
function Arena:playAttack(ref: number, clip: string, opts: any?): any?
	local actor = self.actors[ref]
	if actor == nil or actor.dying then
		return nil
	end
	local o = opts or {}
	local track = Anim.playTrack(actor.model, clip, { impactTime = o.impactTime, onMarker = o.onMarker })
	if track == nil then
		self:_playOn(actor, if clip == "Attack" then "Attack" elseif clip == "Super" then "SuperHit" else "Special")
		return nil
	end
	local times = {}
	local speed = tonumber(track.speed) or 1
	local ni, ir = track.impact, track.impactReal
	for _, m in track.markers or {} do
		if type(m.name) == "string" and string.sub(m.name, 1, 6) == "Impact" then
			local real = if ir and ni then (if m.t <= ni then m.t * ir / ni else ir + (m.t - ni) / speed) else m.t / speed
			table.insert(times, real)
		end
	end
	table.sort(times)
	local duration = tonumber(track.duration) or 0
	if #times > 0 and duration > 0.05 then
		local size = actor.size
		local reach = math.min(size.Z * 0.22, A.gap * 0.45) * (if clip == "Attack" then 1 else 1.4)
		local first, last = times[1], times[#times]
		local rise = math.max(math.min(0.16, first), 0.01)
		local back = math.min(0.3, math.max(duration - last, 0.05))
		actor.motion = {
			fn = function(u: number): CFrame
				local t = u * duration
				local k
				if t < first - rise then
					k = 0
				elseif t < first then
					k = easeOut((t - first + rise) / rise)
				elseif t <= last then
					k = 1
				else
					k = 1 - easeOut(math.min((t - last) / back, 1))
				end
				return CFrame.new(0, 0, -k * reach)
			end,
			start = FxClock.now(),
			duration = duration,
			hold = false,
		}
		actor.dirty = true
	end
	return track
end

--- Angriffsanimationen 11.12.2026: laufenden Angriff abbrechen (Spezial abgebrochen, Dino verlässt das Feld).
function Arena:stopAttack(ref: number)
	local actor = self.actors[ref]
	if actor == nil then
		return
	end
	for _, name in { "Attack", "Special", "Super" } do
		pcall(Anim.stop, actor.model, name)
	end
	actor.motion = nil
	actor.dirty = true
end

--- Kurzes Aufleuchten (Treffer).
function Arena:flash(ref: number, color: Color3, seconds: number?)
	local actor = self.actors[ref]
	if actor == nil then
		return
	end
	actor.flashColor = color
	actor.flashSeconds = seconds or 0.22
	actor.flashUntil = os.clock() + actor.flashSeconds
end

--- Dauerhaftes Leuchten (Spezial wird angesetzt). nil = aus.
function Arena:setGlow(ref: number, color: Color3?)
	local actor = self.actors[ref]
	if actor ~= nil then
		actor.glowColor = color
	end
end

--- Rotes Blinken (Block-Vorwarnung) für `seconds`. 0 = aus.
function Arena:setWarning(ref: number, seconds: number)
	local actor = self.actors[ref]
	if actor ~= nil then
		actor.warnUntil = if seconds > 0 then os.clock() + seconds else 0
	end
end

function Arena:shake(magnitude: number, seconds: number?)
	local duration = seconds or A.shakeSeconds
	local now = FxClock.now()
	self.shakeMag = math.max(magnitude, if now < self.shakeUntil then self.shakeMag else 0)
	self.shakeUntil = now + duration
	self.shakeDuration = duration
end

--[[
	Politur 14.12.2026: Rückstoss des getroffenen Dinos nach Wucht (power 0.5 = leicht … 3 = Super/Krit).
	Schnell zurück, langsamer wieder vor; ersetzt die kurze Bewegung von "Hit" (die Animation selbst läuft weiter).
]]
function Arena:recoil(ref: number, power: number)
	local actor = self.actors[ref]
	if actor == nil or actor.dying then
		return
	end
	local p = math.clamp(power, 0.3, 3)
	local dist = (0.5 + 0.55 * p) * math.clamp(actor.size.Z / 10, 0.7, 2)
	local tilt = 0.035 * p
	actor.motion = {
		fn = function(u: number): CFrame
			-- 22 % der Zeit zurück (bremst aus), der Rest weich wieder vor
			local k
			if u < 0.22 then
				k = 1 - (1 - u / 0.22) ^ 2
			else
				local r = (u - 0.22) / 0.78
				k = 1 - r * r * (3 - 2 * r)
			end
			return CFrame.new(0, 0, k * dist) * CFrame.Angles(-k * tilt, 0, 0)
		end,
		start = FxClock.now(),
		duration = 0.3 + 0.07 * p,
		hold = false,
	}
	actor.dirty = true
end

---------------------------------------------------------------------------
-- Effekte
---------------------------------------------------------------------------

function Arena:_center(ref: number): Vector3?
	local actor = self.actors[ref]
	if actor == nil then
		return nil
	end
	return actor.root.Position + Vector3.new(0, actor.size.Y * 0.5, 0)
end

function Arena:_burstAt(position: Vector3, color: Color3, count: number, power: number)
	if self.destroyed then
		return
	end
	local n = if self.lowQuality then math.ceil(count * 0.5) else count
	for _ = 1, n do
		local s = 0.35 + math.random() * 0.8
		local part = newPart({
			Name = "Spark",
			Size = Vector3.new(s, s, s),
			CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Color = color,
			Material = Enum.Material.Neon,
			Parent = self.folder,
		})
		local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.3 - 0.2, math.random() * 2 - 1)
		if dir.Magnitude < 0.01 then
			dir = Vector3.yAxis
		end
		local goal = position + dir.Unit * power * (0.6 + math.random() * 0.7)
		TweenService:Create(part, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = goal,
			Size = Vector3.new(0.1, 0.1, 0.1),
			Transparency = 1,
		}):Play()
		Debris:AddItem(part, 0.7)
	end
end

--- Treffer-Splitter am Dino einer Einheit.
function Arena:impact(ref: number, color: Color3, strength: number)
	local center = self:_center(ref)
	if center ~= nil then
		self:_burstAt(center, color, math.floor(6 + 10 * strength), 3 + 6 * strength)
	end
end

function Arena:_shockwave(position: Vector3, color: Color3, radius: number, seconds: number)
	if self.destroyed then
		return
	end
	local ring = newPart({
		Name = "Shockwave",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 2, 2),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi * 0.5),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		Parent = self.folder,
	})
	TweenService:Create(ring, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, seconds + 0.1)
end

--- Staub am Boden rund um einen Dino.
function Arena:_dust(ref: number)
	local actor = self.actors[ref]
	if actor == nil or self.destroyed then
		return
	end
	local base = actor.root.Position
	local radius = math.max(actor.size.X, actor.size.Z) * 0.5
	local count = if self.lowQuality then 8 else 16
	for index = 1, count do
		local angle = (index / count) * math.pi * 2
		local start = base + Vector3.new(math.cos(angle) * radius * 0.6, 0.6, math.sin(angle) * radius * 0.6)
		local goal = base + Vector3.new(math.cos(angle) * (radius + 6), 2 + math.random() * 2, math.sin(angle) * (radius + 6))
		local s = 1 + math.random() * 1.5
		local part = newPart({
			Name = "Dust",
			Size = Vector3.new(s, s, s),
			CFrame = CFrame.new(start),
			Color = Color3.fromRGB(170, 150, 120),
			Transparency = 0.2,
			Parent = self.folder,
		})
		TweenService:Create(part, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = goal,
			Size = Vector3.new(s * 2.2, s * 2.2, s * 2.2),
			Transparency = 1,
		}):Play()
		Debris:AddItem(part, 0.9)
	end
	self:shake(0.4, 0.25)
end

--- Knochen fliegen hoch und zerplatzen bunt.
function Arena:_fireworks(ref: number)
	local actor = self.actors[ref]
	if actor == nil then
		return
	end
	local base = actor.root.Position
	for index = 1, 4 do
		task.delay((index - 1) * 0.45, function()
			if self.destroyed then
				return
			end
			local start = base + Vector3.new(math.random(-6, 6), 1, math.random(-8, 2))
			local peak = start + Vector3.new(math.random(-4, 4), 18 + math.random() * 10 + actor.size.Y, 0)
			local bone = newPart({
				Name = "Bone",
				Size = Vector3.new(0.6, 2.4, 0.6),
				CFrame = CFrame.new(start),
				Color = Color3.fromRGB(245, 240, 225),
				Parent = self.folder,
			})
			for _, offset in { 1.2, -1.2 } do
				local knob = newPart({
					Name = "BoneEnd",
					Size = Vector3.new(1.1, 0.7, 1.1),
					CFrame = bone.CFrame * CFrame.new(0, offset, 0),
					Color = Color3.fromRGB(245, 240, 225),
					Anchored = false,
					Parent = bone,
				})
				Util.create("WeldConstraint", { Part0 = bone, Part1 = knob, Parent = knob })
			end
			local tween = TweenService:Create(bone, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(peak) * CFrame.Angles(0, 0, math.pi * 2),
			})
			tween:Play()
			tween.Completed:Once(function()
				if self.destroyed then
					return
				end
				local color = Color3.fromHSV(math.random(), 0.8, 1)
				self:_burstAt(peak, color, 22, 11)
				self:_burstAt(peak, Color3.fromRGB(245, 240, 225), 6, 7)
				bone:Destroy()
			end)
			Debris:AddItem(bone, 2)
		end)
	end
end

--- Ein Meteor schlägt hinter der Arena ein.
function Arena:_meteor()
	if self.destroyed then
		return
	end
	local origin = self.origin
	local halfZ = A.platformSize.Z * 0.5
	local target = origin + Vector3.new(math.random(-30, 30), 0, -halfZ - 30)
	local start = target + Vector3.new(70, 120, -40)
	local meteor = newPart({
		Name = "Meteor",
		Size = Vector3.new(7, 7, 7),
		CFrame = CFrame.new(start),
		Color = Color3.fromRGB(255, 140, 40),
		Material = Enum.Material.Neon,
		Parent = self.folder,
	})
	local a0 = Util.create("Attachment", { Position = Vector3.new(0, 3, 0), Parent = meteor })
	local a1 = Util.create("Attachment", { Position = Vector3.new(0, -3, 0), Parent = meteor })
	Util.create("Trail", {
		Attachment0 = a0,
		Attachment1 = a1,
		Lifetime = 0.6,
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 100), Color3.fromRGB(255, 60, 20)),
		Transparency = NumberSequence.new(0, 1),
		Parent = meteor,
	})
	local tween = TweenService:Create(meteor, TweenInfo.new(1.1, Enum.EasingStyle.Linear), {
		CFrame = CFrame.new(target) * CFrame.Angles(2, 1, 0.5),
	})
	tween:Play()
	tween.Completed:Once(function()
		if self.destroyed then
			return
		end
		self:_shockwave(target + Vector3.new(0, 1, 0), Color3.fromRGB(255, 150, 60), 45, 0.9)
		self:_burstAt(target + Vector3.new(0, 3, 0), Color3.fromRGB(255, 120, 40), 30, 22)
		self:shake(1.4, 0.6)
		meteor:Destroy()
	end)
	Debris:AddItem(meteor, 3)
end

--- Eine goldene Krone fällt auf den Kopf und bleibt dort.
function Arena:_crown(ref: number)
	local actor = self.actors[ref]
	if actor == nil or self.destroyed then
		return
	end
	local head = actor.model:FindFirstChild("Head")
	local headPart: BasePart? = if head ~= nil and head:IsA("BasePart") then head else nil
	local top: Vector3
	local scale: number
	if headPart ~= nil then
		scale = math.clamp(headPart.Size.X / 2.2, 0.6, 3)
		top = headPart.Position + Vector3.new(0, headPart.Size.Y * 0.5 + 0.45 * scale, 0)
	else
		scale = 1
		top = actor.root.Position + Vector3.new(0, actor.size.Y + 0.5, 0)
	end
	local gold = Color3.fromRGB(255, 200, 50)
	local band = newPart({
		Name = "Crown",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.9 * scale, 2.6 * scale, 2.6 * scale),
		CFrame = CFrame.new(top + Vector3.new(0, 25, 0)) * CFrame.Angles(0, 0, math.pi * 0.5),
		Color = gold,
		Material = Enum.Material.Metal,
		Reflectance = 0.2,
		Parent = self.folder,
	})
	for index = 1, 5 do
		local angle = (index / 5) * math.pi * 2
		local spike = newPart({
			Name = "Spike",
			Size = Vector3.new(0.45 * scale, 1.1 * scale, 0.45 * scale),
			CFrame = CFrame.new(band.Position + Vector3.new(math.cos(angle) * 1.1 * scale, 0.9 * scale, math.sin(angle) * 1.1 * scale)),
			Color = gold,
			Material = Enum.Material.Metal,
			Anchored = false,
			Parent = band,
		})
		Util.create("WeldConstraint", { Part0 = band, Part1 = spike, Parent = spike })
	end
	local tween = TweenService:Create(band, TweenInfo.new(0.9, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(top) * CFrame.Angles(0, 0, math.pi * 0.5),
	})
	tween:Play()
	tween.Completed:Once(function()
		if self.destroyed or headPart == nil or band.Parent == nil then
			return
		end
		-- An den Kopf schweissen, damit die Krone die Animation mitmacht. STUDIO-TEST
		band.Anchored = false
		Util.create("WeldConstraint", { Part0 = headPart, Part1 = band, Parent = band })
	end)
end

--[[
	Siegesanimation über Shared.Animations: play(model, "Victory", { style = id, onMarker }).
	Die Marker (Shockwave, Stomp, Firework, Meteor, Crown; Actions.luau von Agent 34) lösen die
	Effekte der Arena aus. Wiederholte Marker (Schleife) höchstens 3-mal. Rückgabe false = kein
	Animations-Modul, dann übernimmt die Ersatz-Variante in Arena:victory.
]]
function Arena:_providerVictory(ref: number, actor: Actor, id: string, claimMeteor: () -> boolean): boolean
	local counts: { [string]: number } = {}
	local function onMarker(marker: string)
		if self.destroyed or actor.model.Parent == nil then
			return
		end
		local count = (counts[marker] or 0) + 1
		counts[marker] = count
		if count > 3 then
			return
		end
		if marker == "Shockwave" then
			local center = self:_center(ref)
			if center ~= nil then
				self:_shockwave(center - Vector3.new(0, actor.size.Y * 0.4, 0), Color3.fromRGB(255, 230, 150), 30, 0.8)
				self:shake(0.8, 0.5)
			end
		elseif marker == "Stomp" then
			self:_dust(ref)
		elseif marker == "Firework" then
			self:_fireworks(ref)
		elseif marker == "Meteor" then
			if count == 1 and claimMeteor() then
				self:_meteor()
			end
		elseif marker == "Crown" then
			if count == 1 then
				self:_crown(ref)
			end
		end
	end
	return Anim.play(actor.model, "Victory", {
		style = id,
		onMarker = function(marker: string)
			-- Fehler in den Effekten dürfen den Takt von Shared.Animations nicht stören.
			pcall(onMarker, marker)
		end,
	})
end

--[[
	Siegesanimation (Config.Battle.victoryAnimations) auf den Feld-Dinos der Sieger.
	refs = Einheiten der Siegerseite, animationId = Auswahl des Siegers (nil = Standard).
]]
function Arena:victory(refs: { number }, animationId: string?)
	local id = animationId or Config.Battle.defaultVictoryAnimationId
	local meteorDone = false
	local function claimMeteor(): boolean
		local first = not meteorDone
		meteorDone = true
		return first
	end
	for _, ref in refs do
		local actor = self.actors[ref]
		if actor ~= nil then
			actor.glowColor = nil
			actor.warnUntil = 0
			if self:_providerVictory(ref, actor, id, claimMeteor) then
				-- Shared.Animations spielt die Siegesanimation; die Effekte folgen ihren Markern.
				continue
			end
			if id == "RoarShockwave" then
				self:play(ref, "Roar")
				task.delay(0.3, function()
					local center = self:_center(ref)
					if center ~= nil then
						self:_shockwave(center - Vector3.new(0, actor.size.Y * 0.4, 0), Color3.fromRGB(255, 230, 150), 30, 0.8)
						self:shake(0.8, 0.5)
					end
				end)
			elseif id == "StompDust" then
				self:play(ref, "Victory")
				for index = 0, 2 do
					task.delay(0.4 + index * 0.8, function()
						self:_dust(ref)
					end)
				end
			elseif id == "BoneFireworks" then
				self:play(ref, "Victory")
				self:_fireworks(ref)
			elseif id == "Meteor" then
				self:play(ref, "Roar")
				if not meteorDone then
					meteorDone = true
					task.delay(0.3, function()
						self:_meteor()
					end)
				end
			elseif id == "CrownDrop" then
				self:play(ref, "Victory")
				self:_crown(ref)
			elseif id == "VictoryDance" then
				self:play(ref, "Dance")
			else
				self:play(ref, "Victory")
			end
		end
	end
end

---------------------------------------------------------------------------
-- Kamera und Takt
---------------------------------------------------------------------------

--[[
	P2-UI Kampf 09.12.2026: schräge Kamera von hinten oben über der eigenen Seite (-X). Blickrichtung
	(cos yaw · cos pitch, -sin pitch, -sin yaw · cos pitch): der eigene Dino steht vorne links, der Gegner hinten
	rechts. Abstand: kleinster Abstand, bei dem alle Ecken der Dinos und Avatare mit Rand (cameraMargin) im Bild
	liegen (Rechnung im Kamera-Raum, für jede Ecke d >= |x| · m / tanH - z bzw. |y| · m / tanV - z).
]]
function Arena:_fitCamera()
	local camera = self.camera
	local viewport = camera.ViewportSize
	local aspect = math.max(viewport.X, 1) / math.max(viewport.Y, 1)
	local maxH, maxX = 6, 6
	local godly, left, rightEdge = false, 0, 0
	local longest = 0
	local points: { Vector3 } = {}
	local function addBox(center: Vector3, half: Vector3, height: number)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(points, Vector3.new(center.X + sx * half.X, 0, center.Z + sz * half.Z))
				table.insert(points, Vector3.new(center.X + sx * half.X, height, center.Z + sz * half.Z))
			end
		end
	end
	for _, actor in self.actors do
		local p = actor.basePivot.Position - self.origin
		local id = actor.model:GetAttribute("DinoId")
		if id == "Aureon" or id == "Malgrath" then godly = true end
		left = math.min(left, p.X - actor.size.Z * 0.5)
		rightEdge = math.max(rightEdge, p.X + actor.size.Z * 0.5)
		maxH = math.max(maxH, actor.size.Y)
		longest = math.max(longest, actor.size.Z)
		maxX = math.max(maxX, math.abs(p.X))
		-- 14.12.2026 (Wunsch des Nutzers: bei ganz grossen Dinos etwas näher): sehr lange Dinos zählen nur mit dem
		-- vorderen Teil (Kopf und Rumpf zur Mitte hin), das Schwanzende darf aus dem Bild ragen. Normale unverändert.
		local length = actor.size.Z
		local halfWidth = math.min(actor.size.X * 0.5, A.cameraHalfWidth or 7) -- 19.12.2026: breite Flossen/Flügel zählen nicht ganz
		local bigLength: number = A.cameraBigLength or 34
		if length > bigLength then
			local kept = bigLength + (length - bigLength) * (A.cameraBigKeep or 0.45)
			local toMiddle = if p.X > 0 then -1 else 1
			local front = p.X + toMiddle * length * 0.5
			addBox(Vector3.new(front - toMiddle * kept * 0.5, 0, p.Z), Vector3.new(kept * 0.5, 0, halfWidth), actor.size.Y)
		else
			addBox(Vector3.new(p.X, 0, p.Z), Vector3.new(actor.size.Z * 0.5, 0, halfWidth), actor.size.Y)
		end
	end
	local dinoPoints = #points -- 19.12.2026: danach kommen nur noch Avatare
	for _, avatar in self.avatars do
		local p = avatar.model:GetPivot().Position - self.origin
		addBox(Vector3.new(p.X, 0, p.Z), Vector3.new(1, 0, 1), avatar.height)
	end
	if #points == 0 then
		addBox(Vector3.zero, Vector3.new(10, 0, 4), 6)
	end
	if self.raidBossRef then godly = false end
	local focusLocal = Vector3.new(maxX * (A.cameraFocusShift or 0), maxH * A.cameraFocusHeight, 0)
	if godly then
		focusLocal = Vector3.new((left + rightEdge) * 0.36, maxH * 0.59, 0)
	end
	local tanV = math.tan(math.rad(A.cameraFov) * 0.5)
	local tanH = tanV * aspect
	-- P2-UI Kampf: nur der Streifen zwischen HUD oben und Fähigkeits-Leiste unten zählt (Handy: mehr Platz oben)
	local compact = viewport.Y < (A.cameraCompactHeight or 0)
	local topReserve = (if compact then A.cameraTopReserveCompact else A.cameraTopReserve) or 0
	local bottomReserve = (if compact then A.cameraBottomReserveCompact else A.cameraBottomReserve) or 0
	local band = math.max(1 - topReserve - bottomReserve, 0.4)
	local tanBand = tanV * band
	local m = A.cameraMargin
	local focus = self.origin + focusLocal
	self.cameraFocus = focus

	--- Kamera für einen Neigungswinkel: (Augenpunkt, Blickrichtung, Abstand).
	local function solve(pitchDeg: number): (Vector3, Vector3, number)
		-- 19.12.2026: lange Dinos mehr von der Seite, sonst steht der eigene vor dem Kampf und die Kamera weit weg
		local sideways = math.clamp((longest - A.cameraSideFrom) / (A.cameraSideFull - A.cameraSideFrom), 0, 1)
		local yawDeg = A.cameraYawDeg + (A.cameraSideYawDeg - A.cameraYawDeg) * sideways
		local yaw, pitch = math.rad(yawDeg), math.rad(pitchDeg)
		local forward = Vector3.new(math.cos(yaw) * math.cos(pitch), -math.sin(pitch), -math.sin(yaw) * math.cos(pitch))
		local right = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		local up = right:Cross(forward).Unit
		local distance = A.cameraMinDistance
		local limit = math.huge
		for index, point in points do
			if index == dinoPoints + 1 and dinoPoints > 0 then
				limit = distance * (A.cameraAvatarExtra or 1.05) -- Avatare schieben die Kamera kaum noch weg
			end
			local rel = point - focusLocal
			local x, y, z = rel:Dot(right), rel:Dot(up), rel:Dot(forward)
			distance = math.max(distance, math.abs(x) * m / tanH - z, math.abs(y) * m / tanBand - z)
		end
		distance = math.min(distance, limit)
		distance = math.clamp(distance, A.cameraMinDistance, A.cameraMaxDistance)
		-- Mitte des Streifens liegt bei (bottom - top) in Bildschirm-Koordinaten (-1 unten .. 1 oben): Kamera parallel
		-- verschieben, damit der Blickpunkt dort erscheint (Blickrichtung bleibt). STUDIO-TEST: Lage am Handy.
		local lift = -(bottomReserve - topReserve) * distance * tanV
		return focus - forward * distance + up * lift, forward, distance
	end

	--[[
		13.12.2026 (Wunsch des Nutzers: "die Kamera darf nicht aus der Arena heraus sein, sonst sieht man die Dinos
		nicht"): grosse Dinos und Bosse brauchen viel Abstand, dann stand die Kamera auf manchen Kampfplätzen hinter
		der Arena-Mauer. Jetzt: freie Sicht vom Blickpunkt zur Kamera prüfen (Strahl, ohne Kampf-Modelle, Figuren und
		durchsichtige Teile). Verdeckt: Kamera steiler stellen (bis cameraMaxPitchDeg, über die Mauer hinweg). Reicht
		auch das nicht: Kamera vor das Hindernis ziehen und den Sichtwinkel so weit öffnen, dass alles im Bild bleibt.
	]]
	local basePitch: number = A.cameraPitchDeg
	local maxPitch: number = math.max(A.cameraMaxPitchDeg or 62, basePitch)
	local pitchStep: number = A.cameraPitchStepDeg or 6
	local eye, forward, distance = solve(basePitch)
	local fov: number = A.cameraFov
	-- Open wings can push the diagonal solution beyond the arena rail.
	-- Frame both fighters from inside it, keeping the regular occlusion fallback.
	if godly then
		local width = rightEdge - left
		local span = math.max(38, width * 1.17 / math.max(aspect, 0.72), maxH * 1.63)
		distance = math.min(89, span * 0.5 / tanV)
		fov = math.min(A.cameraMaxFov or 90, math.deg(2 * math.atan(span * 0.5 / distance)))
		forward = Vector3.new(if left + rightEdge <= 0 then -0.22 else 0.22, -0.21, -0.953).Unit
		eye = focus - forward * distance
	end
	local blocked = self:_cameraBlocked(focus, eye)
	if blocked and godly then fov = A.cameraFov end
	if blocked ~= nil then
		local pitchDeg = basePitch
		while blocked ~= nil and pitchDeg < maxPitch do
			pitchDeg = math.min(pitchDeg + pitchStep, maxPitch)
			eye, forward, distance = solve(pitchDeg)
			blocked = self:_cameraBlocked(focus, eye)
		end
		if blocked ~= nil then
			local free = math.max(blocked - (A.cameraWallPadding or 3), A.cameraMinDistance * 0.5)
			local scale = free / math.max((eye - focus).Magnitude, 0.01)
			eye = focus + (eye - focus) * scale
			-- gleicher Bildausschnitt aus kürzerem Abstand: tan(fov'/2) = tan(fov/2) / scale
			fov = math.min(math.deg(2 * math.atan(math.tan(math.rad(A.cameraFov) * 0.5) / scale)), A.cameraMaxFov or 90)
		end
	end
	self.cameraFov = fov
	self.cameraTarget = CFrame.lookAt(eye, eye + forward)
	self.lastViewport = viewport
	self.lastFitDistance = distance
end

--- Abstand (Studs) vom Blickpunkt bis zum ersten sichtbaren Hindernis Richtung Kamera, oder nil (freie Sicht).
--- Kampf-Modelle (self.folder), Spieler-Figuren und durchsichtige Teile (Glaswand, Sperren) zählen nicht.
function Arena:_cameraBlocked(focus: Vector3, eye: Vector3): number?
	local exclude: { Instance } = { self.folder }
	-- andere Kämpfe und Zuschauer-Ansichten (eigene Ordner im Workspace) verdecken nicht
	for _, child in Workspace:GetChildren() do
		if child.Name == "BattleArena" or child.Name == "SpectateArena" or child.Name == "TutorialArrow" then
			table.insert(exclude, child)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local travelled = 0
	local from = focus
	for _ = 1, 24 do
		params.FilterDescendantsInstances = exclude
		local hit = Workspace:Raycast(from, eye - from, params)
		if hit == nil then
			return nil
		end
		local part = hit.Instance
		-- 15.12.2026 (Wunsch des Nutzers: grosse Dinos verdeckt, leerer Ausschnitt): Teile blendet _hideOccluders
		-- lokal aus, darum bleibt die Kamera stehen. Nur Terrain (nicht ausblendbar) zwingt sie steiler/näher.
		if part:IsA("BasePart") and not part:IsA("Terrain") then
			table.insert(exclude, part)
			-- weiter ab hier (gleicher Strahl)
			travelled += (hit.Position - from).Magnitude
			from = hit.Position
		else
			return travelled + (hit.Position - from).Magnitude
		end
	end
	return nil
end

--[[
	15.12.2026 (Wunsch des Nutzers: "bei grossen Dinos hat man den Screen im Weg, man sieht nur die Arena"):
	Alles zwischen Kamera und Dinos (Mauern, Tribünen, Tafel, Lampen) wird NUR auf diesem Client unsichtbar
	(LocalTransparencyModifier = 1), statt die Kamera vor die Mauer zu ziehen und den Sichtwinkel aufzureissen.
	Strahlen von der Kamera zu je 5 Punkten jedes Dinos (unten, Mitte, oben, vorne, hinten). Boden unter den Dinos
	bleibt (Treffer unterhalb der Fusshöhe). Geprüft alle occlusionInterval s mit der echten Kamera-Lage (auch
	Zoom und Showdown-Einstellungen). destroy() stellt alles wieder her.
]]
local OCCLUSION_INTERVAL = 0.2

function Arena:_hideOccluders(eye: Vector3)
	local hidden = self.hiddenParts
	if hidden == nil then
		hidden = {}
		self.hiddenParts = hidden
	end
	local exclude: { Instance } = { self.folder }
	for _, child in Workspace:GetChildren() do
		if child.Name == "BattleArena" or child.Name == "SpectateArena" or child.Name == "TutorialArrow" then
			table.insert(exclude, child)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local cut = self.cutParts
	for part in hidden do
		if cut == nil or cut[part] == nil then -- weggeschnittene Teile sind viele, trace überspringt sie selbst
			table.insert(exclude, part)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local function trace(target: Vector3, groundY: number)
		for _ = 1, 24 do
			local hit = Workspace:Raycast(eye, target - eye, params)
			if hit == nil then
				return
			end
			local part = hit.Instance
			if not part:IsA("BasePart") or part:IsA("Terrain") then
				return
			end
			if hit.Position.Y > groundY + 0.6 and hidden[part] == nil then
				hidden[part] = part.LocalTransparencyModifier
				part.LocalTransparencyModifier = 1
			end
			params:AddToFilter(part)
		end
	end
	for _, list in { self.actors, self.dyingActors } do
		for _, actor in list do
			local root = actor.root
			if root ~= nil and root.Parent ~= nil then
				local base = actor.basePivot or root.CFrame
				local groundY = base.Position.Y
				local size = actor.size
				local look = base.LookVector
				local mid = Vector3.new(root.Position.X, groundY + size.Y * 0.5, root.Position.Z)
				trace(Vector3.new(mid.X, groundY + size.Y * 0.15, mid.Z), groundY)
				trace(mid, groundY)
				trace(Vector3.new(mid.X, groundY + size.Y * 0.95, mid.Z), groundY)
				trace(mid + look * size.Z * 0.4, groundY)
				trace(mid - look * size.Z * 0.4, groundY)
			end
		end
	end
end

--[[
	19.12.2026 (Wunsch des Nutzers: "Arena, die im Weg ist, soll beim Kampf gar nicht da sein"): Die ganze Arena-Hälfte
	zwischen Kamera und Dinos wird NUR auf diesem Client weggeschnitten (Mauern, Tribünen, Masten, Tafel samt
	Aufschriften). Der Boden und alles hinter den Dinos bleibt. _collectScenery merkt sich die Teile einmal je Kampf
	(auch Teile ohne CanQuery, die die Strahlen von _hideOccluders nicht treffen), _cutScenery prüft sie mit der
	echten Kamera-Lage. _restoreOccluders stellt alles wieder her.
]]
local SCENERY_RADIUS = 420
local SCENERY_FLOOR = 1.5 -- Teile, die höchstens so hoch über den Boden ragen, bleiben (Boden, Linien)

function Arena:_collectScenery(age: string?)
	local scenery: { any } = {}
	self.scenery = scenery
	self.cutParts = {}
	self.cutExtras = {}
	local roots: { Instance } = {}
	local private = Workspace:FindFirstChild("PrivateArena")
	local map = Workspace:FindFirstChild("MapNeu")
	local ageFolder = if map then map:FindFirstChild(age or "Trias") else nil
	if private then
		table.insert(roots, private)
	end
	if ageFolder then
		table.insert(roots, ageFolder)
	end
	local origin: Vector3 = self.origin
	-- Live-Tafel: ihre Aufschrift liegt in PlayerGui (Adornee = Teil)
	local guis: { [Instance]: { Instance } } = {}
	local playerGui = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		for _, gui in playerGui:GetDescendants() do
			if (gui:IsA("SurfaceGui") or gui:IsA("BillboardGui")) and gui.Adornee ~= nil then
				local list = guis[gui.Adornee] or {}
				guis[gui.Adornee] = list
				table.insert(list, gui)
			end
		end
	end
	self.sceneryGuis = guis
	task.spawn(function()
		local count = 0
		for _, root in roots do
			for _, part in root:GetDescendants() do
				count += 1
				if count % 3000 == 0 then
					task.wait()
					if self.destroyed then
						return
					end
				end
				if part:IsA("BasePart") and not part:IsA("Terrain") and (part.Transparency < 1 or guis[part] ~= nil) then
					local cf, half = part.CFrame, part.Size * 0.5
					local rel = cf.Position - origin
					if math.abs(rel.X) < SCENERY_RADIUS and math.abs(rel.Z) < SCENERY_RADIUS then
						local top = rel.Y + math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z
						if top > SCENERY_FLOOR then
							table.insert(scenery, { part = part, x = rel.X, z = rel.Z })
						end
					end
				end
			end
		end
		self.cutEye = nil -- Liste fertig: gleich neu prüfen
	end)
end

function Arena:_setCut(part: BasePart, cut: boolean)
	local hidden = self.hiddenParts
	if cut then
		if hidden[part] == nil then
			hidden[part] = part.LocalTransparencyModifier
		end
		part.LocalTransparencyModifier = 1
		self.cutParts[part] = true
		local extras: { any } = {}
		local function off(item: any)
			if item:IsA("Decal") then -- auch Texture
				table.insert(extras, { item, "LocalTransparencyModifier", item.LocalTransparencyModifier })
				item.LocalTransparencyModifier = 1
			elseif item:IsA("LayerCollector") or item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") or item:IsA("Fire") or item:IsA("Smoke") or item:IsA("Highlight") then
				table.insert(extras, { item, "Enabled", item.Enabled })
				item.Enabled = false
			end
		end
		for _, child in part:GetChildren() do
			off(child)
			if child:IsA("Attachment") then
				for _, inner in child:GetChildren() do
					off(inner)
				end
			end
		end
		for _, gui in self.sceneryGuis[part] or {} do
			off(gui)
		end
		if #extras > 0 then
			self.cutExtras[part] = extras
		end
	else
		part.LocalTransparencyModifier = hidden[part] or 0
		hidden[part] = nil
		self.cutParts[part] = nil
		for _, extra in self.cutExtras[part] or {} do
			extra[1][extra[2]] = extra[3]
		end
		self.cutExtras[part] = nil
	end
end

function Arena:_cutScenery(view: CFrame)
	if self.scenery == nil or #self.scenery == 0 then
		return
	end
	local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
	if flat.Magnitude < 0.05 then
		return
	end
	flat = flat.Unit
	-- Grenze: vorderste Kante der Dinos, von der Kamera aus gesehen
	local near = math.huge
	for _, actor in self.actors do
		local base = actor.basePivot
		local look, right = base.LookVector, base.RightVector
		local depth = (base.Position - self.origin):Dot(flat)
		near = math.min(near, depth - math.abs(look:Dot(flat)) * actor.size.Z * 0.5 - math.abs(right:Dot(flat)) * actor.size.X * 0.5)
	end
	if near == math.huge then
		return
	end
	if self.cutEye ~= nil and self.cutEye:Dot(flat) > 0.998 and math.abs(self.cutNear - near) < 2 then
		return -- Blick kaum verändert
	end
	self.cutEye, self.cutNear = flat, near
	self.hiddenParts = self.hiddenParts or {}
	for _, item in self.scenery do
		local part = item.part
		local cut = item.x * flat.X + item.z * flat.Z < near
		if cut ~= (self.cutParts[part] == true) and part.Parent ~= nil then
			self:_setCut(part, cut)
		end
	end
end

function Arena:_restoreOccluders()
	for _, extras in self.cutExtras or {} do
		for _, extra in extras do
			if extra[1].Parent ~= nil then
				extra[1][extra[2]] = extra[3]
			end
		end
	end
	self.cutExtras, self.cutParts, self.scenery = nil, nil, nil
	local hidden = self.hiddenParts
	self.hiddenParts = nil
	if hidden == nil then
		return
	end
	for part, value in hidden do
		if part.Parent ~= nil then
			part.LocalTransparencyModifier = value
		end
	end
end

function Arena:_updateActor(actor: Actor, clock: number, dt: number)
	local offset = actor.holdOffset
	local motion = actor.motion
	if motion ~= nil then
		local t = (FxClock.now() - motion.start) / motion.duration
		if t >= 1 then
			actor.motion = nil
			if motion.hold then
				actor.holdOffset = motion.fn(1)
			end
			offset = actor.holdOffset
			actor.dirty = true
		else
			offset = motion.fn(math.max(t, 0))
			actor.dirty = true
		end
	elseif not actor.providerIdle and not actor.dying then
		-- Ersatz-Atmen, solange Shared.Animations fehlt.
		offset = offset * CFrame.new(0, math.sin(clock * 2.2 + actor.phase) * actor.size.Y * 0.012, 0)
		actor.dirty = true
	end
	if actor.dirty then
		actor.dirty = motion ~= nil
		actor.root.CFrame = actor.basePivot * offset
		local footprint = (actor :: any).footprint
		if footprint then
			local pos = actor.root.Position
			footprint.CFrame = actor.basePivot.Rotation + Vector3.new(pos.X, actor.basePivot.Y+.07, pos.Z)
		end
	end

	local highlight = actor.highlight
	if clock < actor.warnUntil then
		local pulse = 0.5 + 0.5 * math.sin(clock * 24)
		highlight.Enabled = true
		highlight.FillColor = C.block
		highlight.OutlineColor = C.block
		highlight.FillTransparency = 0.2 + 0.45 * pulse
		highlight.OutlineTransparency = 0
	elseif clock < actor.flashUntil then
		local k = 1 - (actor.flashUntil - clock) / actor.flashSeconds
		highlight.Enabled = true
		highlight.FillColor = actor.flashColor
		highlight.OutlineColor = actor.flashColor
		highlight.FillTransparency = 0.25 + 0.75 * k
		highlight.OutlineTransparency = 0.3 + 0.7 * k
	elseif actor.glowColor ~= nil then
		highlight.Enabled = true
		highlight.FillColor = actor.glowColor
		highlight.OutlineColor = actor.glowColor
		highlight.FillTransparency = 0.8 + 0.1 * math.sin(clock * 7)
		highlight.OutlineTransparency = 0.1
	elseif actor.dying or self.lowQuality then
		highlight.Enabled = false
	else
		highlight.Enabled = true
		highlight.FillTransparency = 1
		highlight.OutlineColor = Look.outline
		highlight.OutlineTransparency = .18
	end

	if actor.rainbow then
		actor.rainbowAcc += dt
		if actor.rainbowAcc >= 1 / A.rainbowHz then
			actor.rainbowAcc = 0
			pcall(DinoBuilder.setHueShift, actor.model, (clock * A.rainbowSpeed) % 1)
		end
	end
end

function Arena:command(ref: number)
	local avatar = self.avatars[ref]
	if avatar and self.showdown then
		avatar.commandAt = os.clock()
		self.showdown:charge(avatar)
	end
end

-- Short directional kick, distinct spark and ground beats at the actual contact marker.
function Arena:contact(ref: number, power: number, color: Color3)
	local actor = self.actors[ref]
	if not actor or self.destroyed then return end
	local now = os.clock()
	if self.kick and now - self.kick.at < 0.1 and power <= self.kick.power then return end
	local pos = actor.root.Position
	local sign = if pos.X > self.origin.X then 1 else -1
	self.kick = { at = now, power = power, sign = sign }
	local center = pos + Vector3.new(-sign * actor.size.Z * 0.28, actor.size.Y * 0.48, 0)
	if power < 3 then
		self:_burstAt(center, if power == 1 then Color3.new(1,1,1) else color, power * 3, 2 + power)
	else
		self:_shockwave(pos + Vector3.yAxis * 0.2, color, power * 2.6, 0.26)
		if power == 4 then
			task.delay(0.13, function()
				if self.destroyed then return end
				self:_shockwave(pos + Vector3.yAxis * 0.35, Color3.new(1,1,1), 15, 0.34)
				self:_burstAt(center, color, 12, 11)
			end)
		end
	end
end

function Arena:_update(dt: number)
	if self.destroyed then
		return
	end
	local clock = os.clock()
	for _, avatar in self.avatars do
		if avatar.pose and clock >= (avatar.nextPose or 0) then
			local t = clock - (avatar.commandAt or -10)
			local wind = math.sin(math.pi * math.clamp(t / 0.6, 0, 1))
			local send = math.clamp((t - 0.43) * 5, 0, 1) * math.clamp((2.95 - t) * 3, 0, 1)
			avatar.pose(clock, wind, send)
			avatar.nextPose = clock + (if t < 2.7 then 1/40 else 1/15)
		end
	end
	for _, actor in self.actors do
		self:_updateActor(actor, clock, dt)
	end
	for _, actor in self.dyingActors do
		self:_updateActor(actor, clock, dt)
	end
	if self.spectator then
		self.camera = Workspace.CurrentCamera
		return
	end

	local camera = Workspace.CurrentCamera
	if self.godlyScene then
		camera.CameraType = Enum.CameraType.Scriptable
		return
	end
	if camera ~= self.camera then
		self.camera = camera
		camera.FieldOfView = self.cameraFov or A.cameraFov
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	if camera.ViewportSize ~= self.lastViewport then
		self:_fitCamera()
	end
	local alpha = 1 - math.exp(-dt * A.cameraSmoothing)
	-- Zoom bei Spezial/Super: enger Sichtwinkel und Blick ein Stück zum Angreifer, danach weich zurück
	local target = self.cameraTarget
	-- 13.12.2026: Sichtwinkel aus _fitCamera (weiter, wenn die Kamera vor eine Mauer gezogen wurde)
	local fov = self.cameraFov or A.cameraFov
	if clock < self.zoomUntil then
		local zoomActor = if self.zoomRef ~= nil then self.actors[self.zoomRef] else nil
		fov = self.zoomFov * ((self.cameraFov or A.cameraFov) / A.cameraFov)
		if zoomActor ~= nil and self.cameraFocus ~= nil then
			local towards = zoomActor.root.Position + Vector3.new(0, zoomActor.size.Y * 0.4, 0)
			local focus = self.cameraFocus:Lerp(towards, A.zoomPull)
			target = CFrame.lookAt(target.Position:Lerp(towards, A.zoomPull * 0.5), focus)
		end
	end
	if self.inShot then
		camera.FieldOfView = fov
	else
		camera.FieldOfView += (fov - camera.FieldOfView) * math.min(alpha * 2, 1)
	end
	self.cameraCurrent = self.cameraCurrent:Lerp(target, alpha)
	local shake = CFrame.identity
	local fxNow = FxClock.now()
	if fxNow < self.shakeUntil then
		-- Politur 14.12.2026: weiches Wackeln (Rauschen statt Zufall je Bild), klingt quadratisch aus
		local k = (self.shakeUntil - fxNow) / math.max(self.shakeDuration or A.shakeSeconds, 0.01)
		local m = self.shakeMag * k * k * 1.6
		local f = fxNow * 26
		shake = CFrame.new(math.noise(f, 1.7) * 2 * m, math.noise(3.1, f) * 2 * m, 0) * CFrame.Angles(0, 0, math.noise(f, 9.3) * m * 0.02)
	end
	local kick = self.kick
	if kick then
		local t = (clock - kick.at) / (0.13 + kick.power * 0.055)
		if t < 1 then
			local k = kick.power * (1-t)^2
			shake *= CFrame.new(kick.sign*k*.14, k*.045, -k*.5) * CFrame.Angles(0,0,kick.sign*k*.009)
		else
			self.kick = nil
		end
	end
	self.inShot = self.showdown and self.showdown:direct(self, clock)
	if not self.inShot then
		camera.CFrame = self.cameraCurrent * shake
		camera.Focus = CFrame.new(self.cameraFocus)
	end
	if self.raidIntro then self.raidIntro() end
	if clock >= (self.nextOcclusion or 0) then
		self.nextOcclusion = clock + OCCLUSION_INTERVAL
		local ok, err = pcall(function()
			self:_cutScenery(camera.CFrame)
			self:_hideOccluders(camera.CFrame.Position)
		end)
		if not ok and not self.occlusionWarned then
			self.occlusionWarned = true
			warn(`[BattleUI] Verdeckung: {err}`)
		end
	end
end

--- Bildschirmpunkt über dem Dino einer Einheit (für Schadenszahlen). heightFactor 1 = Oberkante.
function Arena:screenPoint(ref: number, heightFactor: number?): Vector2?
	local actor = self.actors[ref]
	if actor == nil then
		return nil
	end
	local position = actor.root.Position + Vector3.new(0, actor.size.Y * (heightFactor or 0.9), 0)
	local point, onScreen = self.camera:WorldToViewportPoint(position)
	if not onScreen or point.Z <= 0 then
		return nil
	end
	return Vector2.new(point.X, point.Y)
end

--- Feld-Dinos (refs) einer Seite, die noch stehen.
function Arena:refsOfSide(side: number): { number }
	local list = {}
	for ref, actor in self.actors do
		if actor.side == side and not actor.dying then
			table.insert(list, ref)
		end
	end
	return list
end

function Arena:destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	if self.fx then
		pcall(self.fx.destroy, self.fx) -- Angriffsanimationen: alle Effekte weg
	end
	self.bin.clean()
	for _, actor in self.actors do
		pcall(Anim.stop, actor.model, nil)
	end
	for _, actor in self.dyingActors do
		pcall(Anim.stop, actor.model, nil)
	end
	self.actors = {}
	self.dyingActors = {}
	self:_restoreOccluders()
	self.folder:Destroy()
	if self.spectator then
		return
	end

	local camera = Workspace.CurrentCamera
	local restoreType = self.savedCameraType
	if restoreType == nil or restoreType == Enum.CameraType.Scriptable then
		restoreType = Enum.CameraType.Custom
	end
	camera.CameraType = restoreType
	camera.FieldOfView = self.savedFov or 70
	local character = Players.LocalPlayer.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		camera.CameraSubject = humanoid
	end
end

return Arena
