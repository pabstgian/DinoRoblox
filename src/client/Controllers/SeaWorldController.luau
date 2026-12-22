--!strict
--[[
	SeaWorldController – Licht und Leben der Unterwasserwelt (21.12.2026). Nur lokal (Client), nichts davon repliziert.

	Bauplan: Config/MapLook/SeaWorld.luau `sky`. Zonen liegen in Workspace.Unterwasserwelt/<Zone> (Attribut Origin).
	1. Ausserhalb einer Zone sind ihre Tiere, Pflanzen, Wasserspiegel und Blasen lokal ausgehängt (kosten nichts).
	2. Ist die Kamera in `sky.zone` einer Zone: einhängen, Tiere bewegen (Attribute SeaAnim usw., siehe
	   SeaWorldBuilder/Leben), Licht weich auf das Thema (Lighting, Atmosphere, eigene Effekte SeeFarbe, SeeBloom).
	3. Verlässt die Kamera die Zone: alles zurück, Licht auf den Stand vor dem Betreten (danach übernehmen die
	   Controller der anderen Welten).
	Tut nichts, solange `sky.enabled` nicht true ist oder Workspace.Unterwasserwelt fehlt.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ParkThemeSky = require(script.Parent:WaitForChild("ParkThemeSkyController") :: ModuleScript) :: any

local SeaWorldController = {}

type Anim = { kind: string, parts: { BasePart }, offs: { CFrame }, base: CFrame, center: Vector3, speed: number, amp: number, period: number, phase: number }
type Zone = { id: string, origin: Vector3, hidden: { { inst: Instance, parent: Instance } }, anims: { Anim } }

local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2

local LIGHT = { "ClockTime", "GeographicLatitude", "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient", "ColorShift_Top" }
local ATMOS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
local NEUTRAL_ATMOS: { [string]: any } = { Density = 0, Offset = 0, Color = Color3.fromRGB(199, 199, 199), Decay = Color3.fromRGB(106, 112, 125), Glare = 0, Haze = 0 }
local NEUTRAL_COLOR: { [string]: any } = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
local NEUTRAL_BLOOM: { [string]: any } = { Intensity = 0, Size = 24, Threshold = 2 }
--- Teile der Umgebung, die nur in der Zone sichtbar sind.
local HIDE = { "Pflanzen", "Wasser", "Luftblase" }

local started = false
local cfg: any = nil
local zones: { Zone } = {}
local current: Zone? = nil
local conn: RBXScriptConnection? = nil
local tweens: { Tween } = {}
local targets: { [string]: { inst: Instance, base: { [string]: any }, own: boolean } } = {}
local goals: { [string]: { [string]: any } }? = nil
local token = 0
local clock0 = os.clock()

local DeviceMode = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any

local function num(m: Instance, name: string, default: number): number
	local v = m:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function collect(root: Instance, into: { Anim })
	for _, m in root:GetDescendants() do
		local kind = m:GetAttribute("SeaAnim")
		if m:IsA("Model") and type(kind) == "string" then
			local base = m:GetPivot()
			local parts, offs = {} :: { BasePart }, {} :: { CFrame }
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(parts, p)
					table.insert(offs, base:ToObjectSpace(p.CFrame))
				end
			end
			local center = m:GetAttribute("SeaCenter")
			table.insert(into, {
				kind = kind, parts = parts, offs = offs, base = base,
				center = if typeof(center) == "Vector3" then center else base.Position,
				speed = num(m, "SeaSpeed", 0), amp = num(m, "SeaAmp", 0), period = math.max(num(m, "SeaPeriod", 10), 0.1), phase = num(m, "SeaPhase", 0),
			})
		end
	end
end

local moved: { BasePart } = {}
local cfs: { CFrame } = {}
local acc = 0

local function step(dt: number)
	local zone = current
	if zone == nil then
		return
	end
	if DeviceMode.isPhone() then -- Handy: 30 statt 60 Schritte je Sekunde
		acc += dt
		if acc < 1 / 31 then
			return
		end
		acc = 0
	end
	local t = os.clock() - clock0
	table.clear(moved)
	table.clear(cfs)
	for _, a in zone.anims do
		local w = (t + a.phase) * TAU / a.period
		local up = math.sin(w) * a.amp
		local cf: CFrame
		if a.kind == "wheel" then
			cf = a.base * ANG(0, 0, rad(a.speed) * t)
		elseif a.kind == "bob" then
			cf = (a.base + Vector3.new(math.sin(w * 0.37) * a.amp * 0.6, up, 0)) * ANG(0, rad(a.speed) * t, 0) * ANG(math.sin(w * 0.5) * 0.08, 0, 0)
		else -- orbit, school: Kreis um die Mitte, Nase folgt dem Auf und Ab, leichtes Schlängeln
			cf = CF(a.center + Vector3.new(0, up, 0)) * ANG(0, rad(a.speed) * t, 0) * CF(-a.center) * a.base
			cf *= ANG(math.cos(w) * 0.07, math.sin(t * 1.3 + a.phase) * 0.05, 0)
		end
		if a.kind == "school" then
			for i, p in a.parts do
				local s = t * 1.7 + i * 1.9
				table.insert(moved, p)
				table.insert(cfs, cf * CF(math.sin(s) * 1.4, math.cos(s * 0.8) * 1.1, 0) * a.offs[i] * ANG(0, math.sin(t * 7 + i) * 0.16, 0))
			end
		else
			for i, p in a.parts do
				table.insert(moved, p)
				table.insert(cfs, cf * a.offs[i])
			end
		end
	end
	if #moved > 0 then
		Workspace:BulkMoveTo(moved, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function snapshot(inst: Instance, props: { string }): { [string]: any }
	local out = {}
	for _, name in props do
		out[name] = (inst :: any)[name]
	end
	return out
end

local function make(className: string, name: string, neutral: { [string]: any }): Instance
	local e = Instance.new(className)
	e.Name = name
	for k, v in neutral do
		(e :: any)[k] = v
	end
	e.Parent = Lighting
	return e
end

local function ensureTargets()
	if next(targets) ~= nil then
		return
	end
	targets.lighting = { inst = Lighting, base = snapshot(Lighting, LIGHT), own = false }
	local a = Lighting:FindFirstChildOfClass("Atmosphere")
	if a then
		targets.atmosphere = { inst = a, base = snapshot(a, ATMOS), own = false }
	else
		targets.atmosphere = { inst = make("Atmosphere", "SeeAtmosphere", NEUTRAL_ATMOS), base = NEUTRAL_ATMOS, own = true }
	end
	targets.color = { inst = make("ColorCorrectionEffect", "SeeFarbe", NEUTRAL_COLOR), base = NEUTRAL_COLOR, own = true }
	targets.bloom = { inst = make("BloomEffect", "SeeBloom", NEUTRAL_BLOOM), base = NEUTRAL_BLOOM, own = true }
end

local function play(g: { [string]: { [string]: any } }, seconds: number): Tween?
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local last: Tween? = nil
	for key, props in g do
		local target = targets[key]
		if target and target.inst.Parent ~= nil then
			local p = table.clone(props)
			if key == "lighting" then
				local d = p.ClockTime - Lighting.ClockTime
				if math.abs(d) > 12 then
					p.ClockTime -= math.sign(d) * 24
				end
			end
			local tw = TweenService:Create(target.inst, info, p)
			table.insert(tweens, tw)
			tw:Play()
			last = tw
		end
	end
	return last
end

local function tweening(): boolean
	for _, tw in tweens do
		if tw.PlaybackState == Enum.PlaybackState.Playing then
			return true
		end
	end
	return false
end

--- Hat ein anderer Controller das Licht verstellt?
local function drifted(): boolean
	local g = goals
	if g == nil then
		return false
	end
	local a = targets.atmosphere
	return math.abs(((Lighting.ClockTime - g.lighting.ClockTime + 12) % 24) - 12) > 0.05
		or math.abs(Lighting.Brightness - g.lighting.Brightness) > 0.02
		or (a ~= nil and a.inst.Parent ~= nil and math.abs((a.inst :: any).Density - g.atmosphere.Density) > 0.005)
end

local function show(zone: Zone, visible: boolean)
	for _, h in zone.hidden do
		h.inst.Parent = if visible then h.parent else nil
	end
end

local function enter(zone: Zone)
	token += 1
	current = zone
	show(zone, true)
	local s = cfg.themes[zone.id]
	if s then
		ParkThemeSky.release()
		ensureTargets()
		local l, a = s.lighting, s.atmosphere
		goals = {
			lighting = {
				ClockTime = l.clockTime, GeographicLatitude = l.latitude, Brightness = l.brightness, ExposureCompensation = l.exposure,
				Ambient = l.ambient, OutdoorAmbient = l.outdoorAmbient, ColorShift_Top = l.colorShiftTop,
			},
			atmosphere = { Density = a.density, Offset = a.offset, Color = a.color, Decay = a.decay, Glare = a.glare, Haze = a.haze },
			color = { Brightness = s.color.brightness, Contrast = s.color.contrast, Saturation = s.color.saturation, TintColor = s.color.tint },
			bloom = { Intensity = s.bloom.intensity, Size = s.bloom.size, Threshold = s.bloom.threshold },
		}
		play(goals :: any, cfg.transitionSeconds)
	end
	if conn == nil then
		conn = RunService.RenderStepped:Connect(step)
	end
end

local function leave(zone: Zone)
	current = nil
	goals = nil
	if conn then
		conn:Disconnect()
		conn = nil
	end
	show(zone, false)
	local back = {}
	for key, t in targets do
		back[key] = t.base
	end
	local tw = play(back, cfg.transitionSeconds)
	token += 1
	local mine = token
	if tw then
		tw.Completed:Once(function()
			if mine ~= token then
				return
			end
			for _, t in targets do
				if t.own then
					t.inst:Destroy()
				end
			end
			table.clear(targets)
		end)
	end
end

local function find(pos: Vector3): Zone?
	local z = cfg.zone
	for _, zone in zones do
		local p = pos - zone.origin
		if p.X >= z.xMin and p.X <= z.xMax and p.Y >= z.yMin and p.Y <= z.yMax and p.Z >= z.zMin and p.Z <= z.zMax then
			return zone
		end
	end
	return nil
end

function SeaWorldController:Init() end

function SeaWorldController:Start()
	if started then
		return
	end
	started = true
	local Release = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SeaRelease") :: ModuleScript) :: any
	if not Release.available() then
		return -- nur in Studio (Config/SeaRelease)
	end
	local Sea = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MapLook"):WaitForChild("SeaWorld") :: ModuleScript) :: any
	-- Name über dem Kraken-Portal: gewähltes Reiseziel, sonst der Rückweg (SeaTravelService)
	task.spawn(function()
		local Travel = require(ReplicatedStorage.Shared.Config:WaitForChild("Travel") :: ModuleScript) :: any
		local labels = Workspace:WaitForChild(Travel.sea.labels, 120)
		local player = game:GetService("Players").LocalPlayer
		if labels == nil then
			return
		end
		local function update()
			local place = Travel.byId[player:GetAttribute(Travel.attribute) or ""]
			for _, d in labels:GetDescendants() do
				if d:IsA("TextLabel") then
					d.Text = if place then place.name else Travel.text.seaExit
				end
			end
		end
		player:GetAttributeChangedSignal(Travel.attribute):Connect(update)
		update()
	end)
	cfg = Sea.sky
	if cfg == nil or cfg.enabled ~= true then
		return
	end
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		local root = Workspace:WaitForChild(Sea.folderName, 60)
		if root == nil then
			return
		end
		for _, s in Sea.sets do
			-- StreamingEnabled ist aus: fertige Zonen sind beim Start da, nicht gebaute werden übersprungen
			local folder = root:FindFirstChild(s.id)
			local origin = folder and folder:GetAttribute("Origin")
			if folder and typeof(origin) == "Vector3" then
				local zone: Zone = { id = s.id, origin = origin, hidden = {}, anims = {} }
				collect(folder, zone.anims)
				local leben = folder:FindFirstChild("Leben")
				if leben then
					table.insert(zone.hidden, { inst = leben, parent = folder })
				end
				local env = folder:FindFirstChild("Umgebung")
				for _, name in HIDE do
					local f = env and env:FindFirstChild(name)
					if env and f then
						table.insert(zone.hidden, { inst = f, parent = env })
					end
				end
				show(zone, false)
				table.insert(zones, zone)
			end
		end
		while #zones > 0 do
			local cam = Workspace.CurrentCamera
			if cam then
				local found = find(cam.CFrame.Position)
				if found ~= current then
					if current then
						leave(current)
					end
					if found then
						enter(found)
					end
				elseif current and not tweening() and drifted() then
					play(goals :: any, 1.2)
				end
			end
			task.wait(cfg.checkInterval)
		end
	end)
end

return SeaWorldController
