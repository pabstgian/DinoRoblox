--!strict
--[[
	LobbyFxController – Bewegung und Effekte der neuen Lobby (Neubau Phase 2, Stufe B, 08.12.2026). Nur Anzeige, nur
	lokal (nichts davon repliziert). Tut nichts, solange Config/Map.luau `enabled` false ist oder Workspace.<Map.folderName>
	fehlt.

	Sucht alles mit Tag Look.fxTag ("LobbyFx", gesetzt von MapService/Regions/LobbyDetail und Regions/Fuser) und
	handelt nach dem Attribut Fx:
	  Egg     Model: Ei schwebt auf und ab und dreht sich (PivotTo, nur in Kamera-Nähe Look.fx.distance). Steht das
	          Ei in einem gesperrten EggDisplay, ruht es.
	  EggDisplay  Model "EggDisplay_<EggId>" der Eier-Tribüne (09.12.2026): Sperre pro Spieler. Offen, wenn
	          Config/Eggs `isUnlocked(player, EggId)` true ist (Spieler-Attribut UnlockedEggs, Ids mit Komma; ohne
	          Attribut ist alles gesperrt). Teile mit OpenColor / LockedColor bekommen die passende Farbe, Teile mit
	          OpenTransparency / LockedTransparency die passende Sichtbarkeit (SurfaceGui nur, wenn sichtbar).
	          Lichter und Partikel laufen nur offen.
	  Spin    Model: Strudel-Arme drehen sich um die Portal-Achse (Attribut Speed, gesperrt langsamer). Achse: lokal Z
	          des Pivots (Scheibe, Park-Portal), mit Attribut Axis = "Y" lokal Y (Kugel des Zeitalter-Portals, seit
	          09.12.2026)
	  Pulse   Teil: Transparenz pulsiert (TweenService, endlos, Attribut Phase = Versatz in Sekunden)
	  Portal  Zonen-Model des Zeitalter-Portals: Sperre pro Spieler. Offen, wenn das Spieler-Attribut NextAgeOpen
	          true ist und das Portal im Zeitalter des Spielers steht (Spieler-Attribut Age, sonst Heim-Zeitalter).
	          Offen: Teile mit LockVisual unsichtbar (LocalTransparencyModifier 1, SurfaceGui aus), Strudel voll.
	          Gesperrt: Sperre sichtbar, Teile mit LockDim gedimmt, Partikel und Licht schwächer. Ist das
	          Spieler-Attribut NextAgeHint gesetzt (Text), ersetzt es die Anforderungs-Zeile auf dem Schild.
	  Fuser   Zonen-Model der Fusions-Maschine: Ringe schweben, Kern und Rohr-Ringe pulsieren, Druckanzeige.
	          Attribut Working (Server, Regions/Fuser.setWorking / pulse): Licht heller, Funken und Dampf an,
	          alles schneller, Druck steigt.
	Werte: Config/MapLook/Lobby.luau `fx`. Die Sperre selbst prüft der Server (MapService/Travel).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LobbyFxController = {}

local TWO_PI = math.pi * 2

type EggEntry = { model: Model, base: CFrame, phase: number }
type DisplayEntry = { model: Model, eggId: string, dirty: boolean, locked: boolean?, conn: RBXScriptConnection? }
type SpinEntry = { model: Model, base: CFrame, speed: number, angle: number, axisY: boolean }
type PortalEntry = {
	model: Model,
	age: string,
	dirty: boolean,
	lightBase: { [Light]: number },
	hintLabel: TextLabel?,
	hintText: string?,
	locked: boolean?,
	conn: RBXScriptConnection?,
}
type RingEntry = { part: BasePart, base: CFrame, phase: number }
type NeedleEntry = { part: BasePart, base: CFrame, offset: number }
type FuserEntry = {
	model: Model,
	dirty: boolean,
	working: boolean,
	time: number,
	pressure: number,
	cores: { BasePart },
	shells: { BasePart },
	rings: { RingEntry },
	pipeRings: { RingEntry },
	needles: { NeedleEntry },
	toggles: { ParticleEmitter },
	lights: { [Light]: number },
	sounds: { Sound },
	conns: { RBXScriptConnection },
}

local started = false
local player = Players.LocalPlayer

local fx: any = nil
local homeAge = ""
local eggs: { [Model]: EggEntry } = {}
local spins: { [Model]: SpinEntry } = {}
local pulses: { [BasePart]: Tween } = {}
local portals: { [Model]: PortalEntry } = {}
local fusers: { [Model]: FuserEntry } = {}
local displays: { [Model]: DisplayEntry } = {}
-- Eier in gesperrten Ei-Ensembles (ruhen)
local lockedEggs: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local eggsConfig: any = nil

-- Bereits bewegte Teile behalten ihre Ausgangslage, auch wenn ein Model neu eingesammelt wird.
local baseCf: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function baseOf(part: BasePart): CFrame
	local cf = baseCf[part]
	if cf == nil then
		cf = part.CFrame
		baseCf[part] = cf
	end
	return cf :: CFrame
end

local function numberAttr(inst: Instance, name: string, default: number): number
	local value = inst:GetAttribute(name)
	return if type(value) == "number" then value else default
end

---------------------------------------------------------------------------
-- Eier, Drehen, Pulsieren
---------------------------------------------------------------------------

local function addEgg(model: Model)
	if eggs[model] then
		return
	end
	eggs[model] = { model = model, base = model:GetPivot(), phase = numberAttr(model, "Phase", 0) }
end

local function addSpin(model: Model)
	if spins[model] then
		return
	end
	spins[model] = {
		model = model,
		base = model:GetPivot(),
		speed = numberAttr(model, "Speed", fx.swirlSpeed),
		angle = 0,
		axisY = model:GetAttribute("Axis") == "Y",
	}
end

local function addPulse(part: BasePart)
	if pulses[part] then
		return
	end
	local target = math.max(part.Transparency, fx.pulseTo)
	local info = TweenInfo.new(fx.pulsePeriod, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local tween = TweenService:Create(part, info, { Transparency = target })
	pulses[part] = tween
	local phase = numberAttr(part, "Phase", 0) % (2 * fx.pulsePeriod)
	task.delay(phase, function()
		if pulses[part] == tween and part.Parent then
			tween:Play()
		end
	end)
end

local function removePulse(part: BasePart)
	local tween = pulses[part]
	if tween then
		pulses[part] = nil
		tween:Cancel()
	end
end

---------------------------------------------------------------------------
-- Zeitalter-Portal: Sperre pro Spieler
---------------------------------------------------------------------------

local function playerAge(): string
	local age = player:GetAttribute("Age")
	return if type(age) == "string" and age ~= "" then age else homeAge
end

local function isLocked(entry: PortalEntry): boolean
	if entry.age ~= playerAge() then
		return true
	end
	return player:GetAttribute("NextAgeOpen") ~= true
end

local function findHint(entry: PortalEntry)
	if entry.hintLabel and entry.hintLabel.Parent then
		return
	end
	for _, inst in entry.model:GetDescendants() do
		local lineName = inst:GetAttribute("HintLine")
		if type(lineName) == "string" then
			local gui = inst:FindFirstChildOfClass("SurfaceGui")
			if gui then
				local holder = gui:FindFirstChild("Holder")
				local label = if holder then holder:FindFirstChild(lineName) else nil
				if label and label:IsA("TextLabel") then
					entry.hintLabel = label
					entry.hintText = label.Text
				end
			end
			return
		end
	end
end

local function applyPortal(entry: PortalEntry)
	local locked = isLocked(entry)
	entry.locked = locked
	entry.dirty = false
	local scale = if locked then fx.lockedScale else 1
	for _, inst in entry.model:GetDescendants() do
		if inst:IsA("BasePart") then
			if inst:GetAttribute("LockVisual") then
				inst.LocalTransparencyModifier = if locked then 0 else 1
				for _, child in inst:GetChildren() do
					if child:IsA("SurfaceGui") then
						child.Enabled = locked
					end
				end
			elseif inst:GetAttribute("LockDim") then
				inst.LocalTransparencyModifier = if locked then fx.lockedDim else 0
			end
		elseif inst:IsA("ParticleEmitter") then
			local rate = inst:GetAttribute("BaseRate")
			if type(rate) == "number" then
				inst.Rate = rate * scale
			end
		elseif inst:IsA("Light") then
			local base = entry.lightBase[inst]
			if base == nil then
				base = numberAttr(inst, "BaseBrightness", inst.Brightness)
				entry.lightBase[inst] = base
			end
			inst.Brightness = (base :: number) * scale
		elseif inst:IsA("Sound") then
			local volume = numberAttr(inst, "BaseVolume", inst.Volume)
			inst.Volume = volume * scale
			if not inst.Playing then
				inst.Playing = true
			end
		end
	end
	findHint(entry)
	local label = entry.hintLabel
	if label and label.Parent then
		local hint = player:GetAttribute("NextAgeHint")
		label.Text = if type(hint) == "string" and hint ~= "" then hint else (entry.hintText or label.Text)
	end
end

local function addPortal(model: Model)
	if portals[model] then
		return
	end
	local age = model:GetAttribute("Age")
	local entry: PortalEntry = {
		model = model,
		age = if type(age) == "string" then age else homeAge,
		dirty = true,
		lightBase = {},
		hintLabel = nil,
		hintText = nil,
		locked = nil,
		conn = nil,
	}
	entry.conn = model.DescendantAdded:Connect(function()
		entry.dirty = true
	end)
	portals[model] = entry
	applyPortal(entry)
end

local function refreshPortals(onlyDirty: boolean)
	for model, entry in portals do
		if model.Parent == nil then
			if entry.conn then
				entry.conn:Disconnect()
			end
			portals[model] = nil
		elseif not onlyDirty or entry.dirty then
			local ok, err = pcall(applyPortal, entry)
			if not ok then
				warn(`[LobbyFx] Portal {model.Name}: {err}`)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Eier-Tribüne: Sperre pro Spieler
---------------------------------------------------------------------------

local function isEggOpen(eggId: string): boolean
	if eggsConfig == nil or type(eggsConfig.isUnlocked) ~= "function" then
		return false
	end
	local ok, open = pcall(eggsConfig.isUnlocked, player, eggId)
	return ok and open == true
end

local function applyDisplay(entry: DisplayEntry)
	local open = isEggOpen(entry.eggId)
	entry.locked = not open
	entry.dirty = false
	for _, inst in entry.model:GetDescendants() do
		if inst:IsA("BasePart") then
			local color = inst:GetAttribute(if open then "OpenColor" else "LockedColor")
			if typeof(color) == "Color3" then
				inst.Color = color
			end
			local transparency = inst:GetAttribute(if open then "OpenTransparency" else "LockedTransparency")
			if type(transparency) == "number" then
				inst.Transparency = transparency
				for _, child in inst:GetChildren() do
					if child:IsA("SurfaceGui") then
						child.Enabled = transparency < 1
					end
				end
			end
		elseif inst:IsA("Light") then
			inst.Enabled = open
		elseif inst:IsA("ParticleEmitter") then
			inst.Enabled = open
		elseif inst:IsA("Model") and inst:GetAttribute("Fx") == "Egg" then
			local egg = eggs[inst]
			if not open and egg and not lockedEggs[inst] then
				inst:PivotTo(egg.base) -- gesperrt: Ei ruht in der Ausgangslage
			end
			lockedEggs[inst] = not open
		end
	end
end

local function addDisplay(model: Model)
	if displays[model] then
		return
	end
	local eggId = model:GetAttribute("EggId")
	local entry: DisplayEntry = {
		model = model,
		eggId = if type(eggId) == "string" then eggId else "",
		dirty = true,
		locked = nil,
		conn = nil,
	}
	entry.conn = model.DescendantAdded:Connect(function()
		entry.dirty = true
	end)
	displays[model] = entry
	applyDisplay(entry)
end

local function refreshDisplays(onlyDirty: boolean)
	for model, entry in displays do
		if model.Parent == nil then
			if entry.conn then
				entry.conn:Disconnect()
			end
			displays[model] = nil
		elseif not onlyDirty or entry.dirty then
			local ok, err = pcall(applyDisplay, entry)
			if not ok then
				warn(`[LobbyFx] Ei {model.Name}: {err}`)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Fusions-Maschine
---------------------------------------------------------------------------

local function setWorkingVisuals(entry: FuserEntry)
	local on = entry.working
	for _, emitter in entry.toggles do
		emitter.Enabled = on
	end
	for light, base in entry.lights do
		if light.Parent then
			light.Brightness = base * (if on then fx.workingLight else 1)
		end
	end
	for _, s in entry.sounds do
		if s.Parent then
			s.Playing = on
		end
	end
end

local function collectFuser(entry: FuserEntry)
	entry.dirty = false
	table.clear(entry.cores)
	table.clear(entry.shells)
	table.clear(entry.rings)
	table.clear(entry.pipeRings)
	table.clear(entry.needles)
	table.clear(entry.toggles)
	table.clear(entry.sounds)
	for _, inst in entry.model:GetDescendants() do
		if inst:IsA("BasePart") then
			local role = inst:GetAttribute("FxRole")
			if role == "Core" then
				table.insert(entry.cores, inst)
			elseif role == "Shell" then
				table.insert(entry.shells, inst)
			elseif role == "Ring" then
				table.insert(entry.rings, { part = inst, base = baseOf(inst), phase = numberAttr(inst, "Phase", 0) })
			elseif role == "PipeRing" then
				table.insert(entry.pipeRings, { part = inst, base = baseOf(inst), phase = numberAttr(inst, "Phase", 0) })
			elseif role == "Needle" then
				table.insert(entry.needles, { part = inst, base = baseOf(inst), offset = numberAttr(inst, "PivotOffset", 0) })
			end
		elseif inst:IsA("ParticleEmitter") then
			-- Funken und Dampf (in MapLook enabled = false) laufen nur, solange die Maschine arbeitet.
			local parentRole = inst.Parent and inst.Parent:GetAttribute("FxRole")
			if parentRole == "Spark" or parentRole == "Steam" then
				table.insert(entry.toggles, inst)
			end
		elseif inst:IsA("Light") then
			if entry.lights[inst] == nil then
				entry.lights[inst] = numberAttr(inst, "BaseBrightness", inst.Brightness)
			end
		elseif inst:IsA("Sound") then
			table.insert(entry.sounds, inst)
		end
	end
	setWorkingVisuals(entry)
end

local function addFuser(model: Model)
	if fusers[model] then
		return
	end
	local entry: FuserEntry = {
		model = model,
		dirty = true,
		working = model:GetAttribute("Working") == true,
		time = 0,
		pressure = 0,
		cores = {},
		shells = {},
		rings = {},
		pipeRings = {},
		needles = {},
		toggles = {},
		lights = {},
		sounds = {},
		conns = {},
	}
	table.insert(entry.conns, model.DescendantAdded:Connect(function()
		entry.dirty = true
	end))
	table.insert(entry.conns, model:GetAttributeChangedSignal("Working"):Connect(function()
		entry.working = model:GetAttribute("Working") == true
		setWorkingVisuals(entry)
	end))
	fusers[model] = entry
	collectFuser(entry)
end

local function updateFuser(entry: FuserEntry, dt: number, now: number)
	if entry.dirty then
		collectFuser(entry)
	end
	local working = entry.working
	local speed = if working then fx.workingSpeed else 1
	entry.time += dt * speed
	local t = entry.time
	-- Druck steigt beim Arbeiten, fällt danach langsam
	if working then
		entry.pressure = math.min(1, entry.pressure + dt / fx.pressureRise)
	else
		entry.pressure = math.max(0, entry.pressure - dt / fx.pressureFall)
	end
	for _, ring in entry.rings do
		ring.part.CFrame = ring.base + Vector3.new(0, math.sin(t * fx.ringSpeed + ring.phase) * fx.ringBob, 0)
	end
	local pulseSpeed = TWO_PI / (2 * fx.pulsePeriod) * (if working then fx.workingPulse else 1)
	local wave = math.sin(now * pulseSpeed)
	for _, core in entry.cores do
		core.LocalTransparencyModifier = 0.2 + 0.2 * wave
	end
	for _, shell in entry.shells do
		shell.LocalTransparencyModifier = 0.25 - 0.25 * wave
	end
	for _, ring in entry.pipeRings do
		ring.part.LocalTransparencyModifier = 0.3 + 0.3 * math.sin(now * pulseSpeed * 1.5 + ring.phase)
	end
	local jitter = if working then math.sin(now * 23) * 3 + math.sin(now * 37) * 2 else 0
	local angle = fx.needleMin + (fx.needleMax - fx.needleMin) * entry.pressure + jitter
	for _, needle in entry.needles do
		local pivot = needle.base * CFrame.new(0, -needle.offset, 0)
		needle.part.CFrame = pivot * CFrame.Angles(0, 0, -math.rad(angle)) * CFrame.new(0, needle.offset, 0)
	end
end

---------------------------------------------------------------------------
-- Verteilen, Schleife
---------------------------------------------------------------------------

local function onAdded(inst: Instance)
	local kind = inst:GetAttribute("Fx")
	local ok, err = pcall(function()
		if kind == "Egg" and inst:IsA("Model") then
			addEgg(inst)
			-- Ei kam nach seinem Ensemble (Streaming): Sperre beim nächsten Durchlauf neu setzen
			local display = inst.Parent and displays[inst.Parent :: any]
			if display then
				display.dirty = true
			end
		elseif kind == "EggDisplay" and inst:IsA("Model") then
			addDisplay(inst)
		elseif kind == "Spin" and inst:IsA("Model") then
			addSpin(inst)
		elseif kind == "Pulse" and inst:IsA("BasePart") then
			addPulse(inst)
		elseif kind == "Portal" and inst:IsA("Model") then
			addPortal(inst)
		elseif kind == "Fuser" and inst:IsA("Model") then
			addFuser(inst)
		end
	end)
	if not ok then
		warn(`[LobbyFx] {inst:GetFullName()}: {err}`)
	end
end

local function onRemoved(inst: Instance)
	if inst:IsA("Model") then
		eggs[inst] = nil
		spins[inst] = nil
		local display = displays[inst]
		if display then
			if display.conn then
				display.conn:Disconnect()
			end
			displays[inst] = nil
		end
		local portal = portals[inst]
		if portal then
			if portal.conn then
				portal.conn:Disconnect()
			end
			portals[inst] = nil
		end
		local fuser = fusers[inst]
		if fuser then
			for _, conn in fuser.conns do
				conn:Disconnect()
			end
			fusers[inst] = nil
		end
	elseif inst:IsA("BasePart") then
		removePulse(inst)
	end
end

local function near(position: Vector3, camPos: Vector3): boolean
	return (position - camPos).Magnitude <= fx.distance
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local now = os.clock()
	for model, entry in eggs do
		if model.Parent == nil then
			eggs[model] = nil
		elseif not lockedEggs[model] and near(entry.base.Position, camPos) then
			local bob = math.sin((now + entry.phase) * TWO_PI / fx.eggPeriod) * fx.eggBob
			model:PivotTo(entry.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, now * fx.eggSpin + entry.phase, 0))
		end
	end
	for model, entry in spins do
		if model.Parent == nil then
			spins[model] = nil
		elseif near(entry.base.Position, camPos) then
			local portal = model.Parent and portals[model.Parent :: any]
			local speed = entry.speed * (if portal and portal.locked then fx.lockedScale else 1)
			entry.angle = (entry.angle + dt * speed) % TWO_PI
			local turn = if entry.axisY then CFrame.Angles(0, entry.angle, 0) else CFrame.Angles(0, 0, entry.angle)
			model:PivotTo(entry.base * turn)
		end
	end
	for model, entry in fusers do
		if model.Parent == nil then
			fusers[model] = nil
		elseif near(model:GetPivot().Position, camPos) then
			updateFuser(entry, dt, now)
		end
	end
end

function LobbyFxController:Start()
	if started then
		return
	end
	local configFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
	local okMap, Map = pcall(require, configFolder:WaitForChild("Map") :: ModuleScript)
	if not okMap or type(Map) ~= "table" or (Map :: any).enabled ~= true then
		return -- neue Map aus: nichts tun
	end
	local okLook, Look = pcall(require, configFolder:WaitForChild("MapLook"):WaitForChild("Lobby") :: ModuleScript)
	if not okLook or type(Look) ~= "table" then
		warn("[LobbyFx] Config/MapLook/Lobby fehlt.")
		return
	end
	local map: any = Map
	local look: any = Look
	-- STUDIO-TEST: Baut der Server die Map erst nach dem Beitritt, reichen 60 Sekunden Wartezeit?
	local root = Workspace:WaitForChild(map.folderName, 60)
	if root == nil then
		return -- Map-Modelle fehlen: nichts tun
	end
	started = true
	fx = look.fx
	-- Config/Eggs (Vertrag der Spiellogik): fehlt es, bleiben alle Eier gesperrt
	local okEggs, Eggs = pcall(function()
		return require(configFolder:WaitForChild("Eggs", 10) :: ModuleScript)
	end)
	eggsConfig = if okEggs and type(Eggs) == "table" then Eggs else nil
	if eggsConfig == nil then
		warn("[LobbyFx] Config/Eggs fehlt: alle Eier bleiben gesperrt.")
	end
	homeAge = if map.ages and map.ages[1] then map.ages[1].id else ""

	local tag: string = look.fxTag
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(onRemoved)
	for _, inst in CollectionService:GetTagged(tag) do
		onAdded(inst)
	end

	for _, name in { "NextAgeOpen", "Age", "NextAgeHint" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refreshPortals(false)
		end)
	end
	local eggAttribute = if eggsConfig and type(eggsConfig.ATTRIBUTE) == "string" then eggsConfig.ATTRIBUTE else "UnlockedEggs"
	player:GetAttributeChangedSignal(eggAttribute):Connect(function()
		refreshDisplays(false)
	end)
	-- Nachgestreamte Teile (Streaming) regelmässig nachziehen
	task.spawn(function()
		while true do
			task.wait(3)
			refreshPortals(true)
			refreshDisplays(true)
		end
	end)

	local warned = false
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok and not warned then
			warned = true -- nur einmal melden, nicht jedes Bild
			warn(`[LobbyFx] {err}`)
		end
	end)
end

return LobbyFxController
