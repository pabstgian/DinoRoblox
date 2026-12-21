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
type DisplayEntry = { model: Model, open: boolean?, dirty: boolean, conns: { RBXScriptConnection } }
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

-- 17.12.2026 (Wunsch des Nutzers: Performance ohne Qualitätsverlust):
--  * Models ganz ausserhalb des Kamerabilds werden nicht bewegt (Kugel-gegen-Sichtkegel-Test mit Zuschlag). Ihre
--    Lage hängt nur von der Zeit ab; kommen sie ins Bild, stehen sie sofort richtig. Spart Skript- und Engine-Arbeit
--    (jedes bewegte verankerte Teil lässt die Engine Render-Cluster neu bauen).
--  * Puls-Tweens weiter als PULSE_PAUSE_DISTANCE von der Kamera (andere Zeitalter, 4000 Studs entfernt) pausieren.
local PULSE_PAUSE_DISTANCE = 1000
local PULSE_CHECK_SECONDS = 0.5
local VIEW_MARGIN = 1.25 -- Sicherheitszuschlag auf den Radius
local radii: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function dropMoveCache(model: Model)
	radii[model] = nil
end

--- Radius einer Kugel um den Pivot, die das Model in jeder Drehung/Lage umschliesst (einmal gemessen).
local function radiusOf(model: Model): number
	local r = radii[model]
	if r == nil then
		local ok, cf, size = pcall(function()
			return model:GetBoundingBox()
		end)
		r = if ok then (size :: Vector3).Magnitude / 2 + ((cf :: CFrame).Position - model:GetPivot().Position).Magnitude + 2
			else 60
		radii[model] = r
	end
	return r :: number
end

--- true, wenn die Kugel (Mitte, Radius) ganz ausserhalb des Sichtkegels der Kamera liegt.
local function outOfView(camera: Camera, center: Vector3, radius: number): boolean
	local rel = camera.CFrame:PointToObjectSpace(center)
	local depth = -rel.Z
	local r = radius * VIEW_MARGIN
	if depth < -r then
		return true
	end
	local view = camera.ViewportSize
	local tanV = math.tan(math.rad(camera.FieldOfView) / 2)
	local tanH = tanV * (if view.Y > 0 then view.X / view.Y else 1)
	if (math.abs(rel.X) - depth * tanH) / math.sqrt(1 + tanH * tanH) > r then
		return true
	end
	if (math.abs(rel.Y) - depth * tanV) / math.sqrt(1 + tanV * tanV) > r then
		return true
	end
	return false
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

-- A locked shell has its own mark in each lobby. Keep it on the shell mesh,
-- not the whole model (which can include tall horns, a crown or a nest).
local MYSTERY_DISTANCE = 32
type Glyph = { anchor: Attachment, gui: BillboardGui, label: TextLabel, stroke: UIStroke }
type Mystery = { part: BasePart, offset: Vector3, height: number, depth: number, glyph: Glyph? }
local mysteries: { [Model]: Mystery } = {}

local function makeGlyph(part: BasePart): Glyph
	local anchor = Instance.new("Attachment")
	anchor.Name = "EggMysteryAnchor"
	local gui = Instance.new("BillboardGui")
	gui.Name = "EggMystery"
	gui.Active = false
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = MYSTERY_DISTANCE
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromOffset(100, 100)
	label.AutoLocalize = false
	label.Text = "?"
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 248, 222)
	label.TextScaled = false
	label.TextSize = 90
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(12, 12, 24)
	stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	stroke.Thickness = 0.067
	stroke.Parent = label
	anchor.Parent = part
	gui.Adornee = anchor
	gui.Parent = part
	-- TextScaled stops growing on large eggs. Scale a fixed-size glyph from
	-- the billboard's projected height, keeping layout independent of the text.
	local scale = Instance.new("UIScale")
	scale.Parent = label
	local function resize()
		if gui.Enabled then
			scale.Scale = math.clamp(gui.AbsoluteSize.Y / 100, 0.01, 2.65)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	gui:GetPropertyChangedSignal("Enabled"):Connect(resize)
	resize()
	return { anchor = anchor, gui = gui, label = label, stroke = stroke }
end

local function syncMystery(model: Model, body: Instance?)
	local part: BasePart? = nil
	local offset = Vector3.zero
	local size = Vector3.zero
	local reach = 0
	if body and body:IsA("BasePart") then
		part, size = body, body.Size
	elseif body and body:IsA("Model") then
		local volume = 0
		local parts = body:GetDescendants()
		for _, item in parts do
			if item:IsA("BasePart") and item.Name:sub(1, 4) == "Egg_" then
				local s = item.Size
				local v = s.X * s.Y * s.Z
				if v > volume then
					part, size, volume = item, s, v
				end
			end
		end
		if part then
			-- Only protrusions crossing the middle of the shell can hide the mark.
			-- Cache their horizontal reach once. A high crown alone adds no depth.
			local band = math.max(size.X, size.Y, size.Z) * 0.24
			for _, detail in parts do
				if detail:IsA("BasePart") and detail.Name:sub(1, 4) ~= "Egg_" and detail.Transparency < 1 then
					local d = detail.Position - part.Position
					local s = detail.Size
					if math.abs(d.Y) <= band + s.Y * 0.5 then
						local radius = math.sqrt(s.X * s.X + s.Z * s.Z) * 0.5
						reach = math.max(reach, math.sqrt(d.X * d.X + d.Z * d.Z) + radius)
					end
				end
			end
		else
			-- A procedural, multi-part fallback has no main imported mesh.
			part = body:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local cf, bounds = body:GetBoundingBox()
				offset, size = cf.Position - part.Position, bounds
			end
		end
	end
	local old = mysteries[model]
	if old and old.part ~= part then
		if old.glyph then
			old.glyph.gui:Destroy()
			old.glyph.anchor:Destroy()
		end
		mysteries[model] = nil
	end
	if part then
		local height = math.max(size.X, size.Y, size.Z)
		local depth = math.clamp(reach + height * 0.06, height * 0.61, height * 0.91)
		mysteries[model] = {
			part = part, offset = offset, height = height, depth = depth,
			glyph = if old and old.part == part then old.glyph else nil,
		}
	end
end

local function updateMysteries()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for model, item in mysteries do
		if not item.part.Parent then
			syncMystery(model, nil)
			continue
		end
		local center = item.part.Position + item.offset
		local delta = eye - center
		local distance = delta.Magnitude
		local depth = item.depth
		if distance >= MYSTERY_DISTANCE or distance <= depth + 0.5 then
			if item.glyph and item.glyph.gui.Enabled then item.glyph.gui.Enabled = false end
			continue
		end
		-- Move along the sightline and compensate for perspective. This keeps
		-- the mark centered even near screen edges, with normal 3D occlusion.
		local glyph = item.glyph or makeGlyph(item.part)
		item.glyph = glyph
		local fraction = depth / distance
		local side = item.height * 0.67 * (1 - fraction)
		local fade = math.clamp((distance - MYSTERY_DISTANCE + 6) / 6, 0, 1)
		glyph.anchor.WorldPosition = center + delta * fraction
		glyph.gui.Size = UDim2.fromScale(side, side)
		glyph.label.TextTransparency = fade
		glyph.stroke.Transparency = fade
		if not glyph.gui.Enabled then glyph.gui.Enabled = true end
	end
end

local function applyDisplay(entry: DisplayEntry, changedOnly: boolean?)
	local eggId = entry.model:GetAttribute("EggId")
	local open = type(eggId) == "string" and isEggOpen(eggId)
	if changedOnly and not entry.dirty and entry.open == open then return end
	entry.open = open
	entry.dirty = false
	local lockedBody: Instance? = nil
	for _, inst in entry.model:GetDescendants() do
		if inst:IsA("BasePart") then
			local color = inst:GetAttribute(if open then "OpenColor" else "LockedColor")
			if typeof(color) == "Color3" then
				inst.Color = color
			end
			local material = inst:GetAttribute("OpenMaterial")
			if type(material) == "string" then
				inst.Material = if open then (Enum.Material:FromName(material) or Enum.Material.SmoothPlastic) else Enum.Material.SmoothPlastic
			end
			local reflectance = inst:GetAttribute("OpenReflectance")
			if type(reflectance) == "number" then
				inst.Reflectance = if open then reflectance else 0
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
		elseif inst:IsA("Highlight") and inst.Name == "EggOutline" then
			-- 19.12.2026 (Wunsch des Nutzers): kein schwarzer Rand mehr um offene Eier. Er zeichnete auch Linien um Splitter vor
			-- dem Ei und quer über das Preisschild. Das Highlight bleibt nur als Merker für den Ei-Körper (syncMystery).
			inst.Enabled = false
			if not open then lockedBody = inst.Parent end
		elseif inst:IsA("Light") then
			inst.Enabled = open
		elseif inst:IsA("ParticleEmitter") then
			inst.Enabled = open
			if not open then inst:Clear() end
		elseif inst:IsA("Model") and inst:GetAttribute("Fx") == "Egg" then
			local egg = eggs[inst]
			if not open and egg and not lockedEggs[inst] then
				inst:PivotTo(egg.base) -- gesperrt: Ei ruht in der Ausgangslage
			end
			lockedEggs[inst] = not open
		end
	end
	syncMystery(entry.model, lockedBody)
end

local function addDisplay(model: Model)
	if displays[model] then
		return
	end
	local entry: DisplayEntry = { model = model, open = nil, dirty = false, conns = {} }
	-- A streamed shell can arrive after its display. Refresh the whole batch
	-- once, using the latest player unlocks and the latest stand ID.
	local function queueRefresh()
		if entry.dirty then return end
		entry.dirty = true
		task.defer(function()
			if displays[model] == entry and model.Parent and entry.dirty then
				applyDisplay(entry)
			end
		end)
	end
	table.insert(entry.conns, model.DescendantAdded:Connect(queueRefresh))
	table.insert(entry.conns, model:GetAttributeChangedSignal("EggId"):Connect(queueRefresh))
	displays[model] = entry
	applyDisplay(entry)
end

local function removeDisplay(model: Model)
	local entry = displays[model]
	if entry then
		displays[model] = nil
		syncMystery(model, nil)
		for _, conn in entry.conns do conn:Disconnect() end
	end
end

local function refreshDisplays()
	for model, entry in displays do
		if model.Parent == nil then
			removeDisplay(model)
		else
			local ok, err = pcall(applyDisplay, entry, true)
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

local function updateFuser(entry: FuserEntry, dt: number, now: number, visible: boolean?)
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
	if visible == false then
		return -- 17.12.2026: ausserhalb des Bildes nur Zeit und Druck weiterführen, keine Teile anfassen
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
			-- The egg's tag may arrive after the shell itself.
			local display = inst.Parent and displays[inst.Parent :: any]
			if display then
				applyDisplay(display)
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
		dropMoveCache(inst) -- 17.12.2026
		removeDisplay(inst)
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

-- 17.12.2026: Puls-Tweens fern der Kamera pausieren, in der Nähe weiterlaufen lassen (nur selbst pausierte).
local pulseCheckTimer = 0
local function updatePulses(camPos: Vector3)
	for part, tween in pulses do
		if part.Parent == nil then
			continue
		end
		local far = (part.Position - camPos).Magnitude > PULSE_PAUSE_DISTANCE
		local state = tween.PlaybackState
		if far and state == Enum.PlaybackState.Playing then
			tween:Pause()
		elseif not far and state == Enum.PlaybackState.Paused then
			tween:Play()
		end
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local now = os.clock()
	pulseCheckTimer += dt
	if pulseCheckTimer >= PULSE_CHECK_SECONDS then
		pulseCheckTimer = 0
		updatePulses(camPos)
	end
	for model, entry in eggs do
		if model.Parent == nil then
			eggs[model] = nil
			dropMoveCache(model)
		elseif
			not lockedEggs[model]
			and near(entry.base.Position, camPos)
			and not outOfView(camera, entry.base.Position, radiusOf(model)) -- 17.12.2026
		then
			local bob = math.sin((now + entry.phase) * TWO_PI / fx.eggPeriod) * fx.eggBob
			model:PivotTo(entry.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, now * fx.eggSpin + entry.phase, 0))
		end
	end
	for model, entry in spins do
		if model.Parent == nil then
			spins[model] = nil
			dropMoveCache(model)
		elseif near(entry.base.Position, camPos) and not outOfView(camera, entry.base.Position, radiusOf(model)) then -- 17.12.2026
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
			local pivotPos = model:GetPivot().Position
			updateFuser(entry, dt, now, not outOfView(camera, pivotPos, radiusOf(model))) -- 17.12.2026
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
	RunService:BindToRenderStep("DinosaurrEggMystery", Enum.RenderPriority.Camera.Value + 1, updateMysteries)
	local eggAttribute = if eggsConfig and type(eggsConfig.ATTRIBUTE) == "string" then eggsConfig.ATTRIBUTE else "UnlockedEggs"
	player:GetAttributeChangedSignal(eggAttribute):Connect(function()
		refreshDisplays()
	end)
	-- Nachgestreamte Teile (Streaming) regelmässig nachziehen
	task.spawn(function()
		while true do
			task.wait(3)
			refreshPortals(true)
		end
	end)

	local warned = false
	-- 19.12.2026: am Handy Eier, Portal-Räder und Fusions-Maschine mit 30 statt 60 Schritten je Sekunde
	local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any
	local stepAcc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if DeviceMode.isPhone() then
			stepAcc += dt
			if stepAcc < 1 / 31 then
				return
			end
			dt = stepAcc
			stepAcc = 0
		end
		local ok, err = pcall(step, dt)
		if not ok and not warned then
			warned = true -- nur einmal melden, nicht jedes Bild
			warn(`[LobbyFx] {err}`)
		end
	end)
end

return LobbyFxController
