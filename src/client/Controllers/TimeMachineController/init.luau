--!strict
--[[
	TimeMachineController – zeigt für den lokalen Spieler die Zeitmaschine statt des Zeitalter-Portals (17.12.2026,
	Wunsch des Nutzers: "nach dem dritten Rebirth wird das Portal in der Mitte zu einer Zeitmaschine", "erst nach dem
	letzten Boss begehbar", Eiszeit-Look). Nur Optik; reisen und prüfen tut der Server (Services/TimeMachineService).

	Quelle: Spieler-Attribute TimeMachine ("hidden"/"locked"/"open", Server), Age, NextAgeOpen, InDrachenwelt.
	  hidden  nichts ändern (Portal wie bisher)
	  locked  seit 19.12.2026 wie hidden (normales Portal; was fehlt, steht auf dem Schild: NextAgeHint)
	  open    alles leuchtet und dreht sich; Schild "Zeitmaschine / zur Drachenwelt"
	Das Original-Portal (Rippen, Krone, Kugel, Sperr-Optik, Stele) wird lokal unsichtbar (LocalTransparencyModifier,
	Effekte aus, CanCollide aus); Sockel, Schild, Prompt und Auslöser-Kugel bleiben. Modell: Shared/TimeMachineModel,
	nur EINE Kopie im aktuellen Zeitalter. Animation nur in der Nähe (Config.animateWithin), gedrosselt
	(Config.animateFps). Beim Wechsel in die Drachenwelt und zurück: kurzer heller Übergang.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Map: any = require(ConfigFolder:WaitForChild("Map") :: ModuleScript)
local TMModel: any = require(Shared:WaitForChild("TimeMachineModel") :: ModuleScript)
local TMMesh: any = require(Shared:WaitForChild("TimeMachineMesh") :: ModuleScript)
local Reise: any = require(script:WaitForChild("Reise") :: ModuleScript)

local localPlayer = Players.LocalPlayer

local TimeMachineController = {}

--- Teile des Original-Portals, die bleiben (Sockel, Schild, Prompt, Auslöser).
local KEEP: { [string]: boolean } = {
	Dais1 = true, Dais2 = true, Dais3 = true, DaisBand1 = true, DaisBand2 = true, DaisBand3 = true,
	BaseGlow = true, BaseInner = true, BaseRivet = true, PromptAnchor = true, Label = true, TravelTrigger = true,
}
--- "Strom"-Teile (an nur bei open), alle anderen Swirl-Teile = Strudel (an bei open oder NextAgeOpen).
local POWER: { [string]: boolean } = {
	CrystalCore = true, CrystalTop = true, CrystalBottom = true, DomeCore = true, HourGem = true, FloorRune = true,
}
local OFF_COLOR = Color3.fromHex("#6E7F92")

type Spin = { model: Model, base: CFrame, speed: number, axis: string, angle: number, group: string }
type Look = { part: BasePart, color: Color3, material: Enum.Material, group: string }

local current = {
	age = nil :: string?,
	portal = nil :: Model?,
	model = nil :: Model?,
	spins = {} :: { Spin },
	looks = {} :: { Look },
	lights = {} :: { { light: Light, group: string } },
	emitters = {} :: { { emitter: ParticleEmitter, group: string } },
	hidden = {} :: { [Instance]: any },
	collide = {} :: { [BasePart]: boolean },
	conns = {} :: { RBXScriptConnection },
	labelTexts = nil :: { title: string, subtitle: string }?,
	swirlOn = false,
	powerOn = false,
}

local bossName: string = Cfg.bossFallbackName
do
	local ok, trainers = pcall(function()
		return require(ConfigFolder:WaitForChild("Trainers") :: ModuleScript)
	end)
	if ok and type(trainers) == "table" then
		local found: string? = nil
		local function scan(t: any, depth: number)
			if found or depth > 4 or type(t) ~= "table" then
				return
			end
			if t.id == Cfg.bossId and type(t.name) == "string" then
				found = t.name
				return
			end
			for _, v in t do
				scan(v, depth + 1)
			end
		end
		scan(trainers, 0)
		if found then
			bossName = found
		end
	end
end

local function fill(text: string, values: { [string]: string }): string
	return (string.gsub(text, "{(%w+)}", function(key: string)
		return values[key] or ("{" .. key .. "}")
	end))
end

---------------------------------------------------------------------------
-- Original-Portal ein-/ausblenden
---------------------------------------------------------------------------

-- LobbyFxController stellt die Sperr-Optik (LockVisual/LockDim, SurfaceGui) bei NextAgeOpen selbst um: darum
-- hält ein Property-Signal jedes versteckte Teil auf unsichtbar, solange die Zeitmaschine steht.
local function hideInstance(inst: Instance)
	if current.hidden[inst] ~= nil then
		return
	end
	if inst:IsA("BasePart") then
		current.hidden[inst] = inst.LocalTransparencyModifier
		inst.LocalTransparencyModifier = 1
		-- unsichtbare Rippen sollen die eigene Figur nicht blockieren (lokal, nur für diesen Spieler)
		if inst.CanCollide then
			current.collide[inst] = true
			inst.CanCollide = false
		end
		table.insert(current.conns, inst:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
			if current.hidden[inst] ~= nil and inst.LocalTransparencyModifier ~= 1 then
				inst.LocalTransparencyModifier = 1
			end
		end))
	elseif inst:IsA("ParticleEmitter") or inst:IsA("Light") or inst:IsA("Beam") or inst:IsA("Trail") or inst:IsA("LayerCollector") then
		current.hidden[inst] = (inst :: any).Enabled
		;(inst :: any).Enabled = false
		table.insert(current.conns, inst:GetPropertyChangedSignal("Enabled"):Connect(function()
			if current.hidden[inst] ~= nil and (inst :: any).Enabled then
				(inst :: any).Enabled = false
			end
		end))
	end
end

local function hideBranch(inst: Instance)
	hideInstance(inst)
	for _, d in inst:GetDescendants() do
		hideInstance(d)
	end
end

local function restoreHidden()
	for inst, value in current.hidden do
		if inst.Parent then
			if inst:IsA("BasePart") then
				inst.LocalTransparencyModifier = value
			else
				(inst :: any).Enabled = value
			end
		end
	end
	table.clear(current.hidden)
	for inst in current.collide do
		if inst.Parent then
			inst.CanCollide = true
		end
	end
	table.clear(current.collide)
end

local function setLabel(portal: Model, on: boolean)
	local label = portal:FindFirstChild("Label")
	local gui = if label then label:FindFirstChild("NameGui") else nil
	local title = if gui then gui:FindFirstChild("Title") else nil
	local subtitle = if gui then gui:FindFirstChild("Subtitle") else nil
	if not (title and title:IsA("TextLabel") and subtitle and subtitle:IsA("TextLabel")) then
		return
	end
	if on then
		if current.labelTexts == nil then
			current.labelTexts = { title = title.Text, subtitle = subtitle.Text }
		end
		title.Text = Cfg.text.title
		local state = localPlayer:GetAttribute(Cfg.attributes.state)
		if state == "open" then
			subtitle.Text = Cfg.text.open
		elseif localPlayer:GetAttribute("NextAgeOpen") == true and current.labelTexts then
			subtitle.Text = current.labelTexts.subtitle
		else
			subtitle.Text = fill(Cfg.text.locked, { boss = bossName })
		end
	elseif current.labelTexts then
		title.Text = current.labelTexts.title
		subtitle.Text = current.labelTexts.subtitle
		current.labelTexts = nil
	end
end

---------------------------------------------------------------------------
-- Modell
---------------------------------------------------------------------------

local function clear()
	for _, c in current.conns do
		c:Disconnect()
	end
	table.clear(current.conns)
	restoreHidden()
	if current.portal then
		setLabel(current.portal, false)
	end
	if current.model then
		current.model:Destroy()
	end
	current.model = nil
	current.portal = nil
	current.age = nil
	table.clear(current.spins)
	table.clear(current.looks)
	table.clear(current.lights)
	table.clear(current.emitters)
end

local function findPortal(age: string): Model?
	local root = Workspace:FindFirstChild(Map.folderName)
	local ageFolder = if root then root:FindFirstChild(age) else nil
	local lobby = if ageFolder then ageFolder:FindFirstChild("Lobby") else nil
	if lobby == nil then
		return nil
	end
	local stations = lobby:FindFirstChild("Stations")
	local direct = if stations then stations:FindFirstChild("AgePortal") else nil
	if direct and direct:IsA("Model") then
		return direct
	end
	for _, d in lobby:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Zone") == "AgePortal" then
			return d
		end
	end
	return nil
end

local function groupOf(inst: Instance): string
	return if POWER[inst.Name] then "power" else "swirl"
end

local function applyLook()
	local state = localPlayer:GetAttribute(Cfg.attributes.state)
	current.powerOn = state == "open"
	current.swirlOn = state == "open" or localPlayer:GetAttribute("NextAgeOpen") == true
	for _, look in current.looks do
		local on = if look.group == "power" then current.powerOn else current.swirlOn
		if on then
			look.part.Color = look.color
			look.part.Material = look.material
		else
			look.part.Color = look.color:Lerp(OFF_COLOR, 0.7)
			look.part.Material = Enum.Material.SmoothPlastic
		end
	end
	for _, l in current.lights do
		l.light.Enabled = if l.group == "power" then current.powerOn else current.swirlOn
	end
	for _, e in current.emitters do
		e.emitter.Enabled = if e.group == "power" then current.powerOn else current.swirlOn
	end
	if current.portal then
		setLabel(current.portal, true)
	end
end

local function build(age: string, portal: Model): boolean
	local base = portal:FindFirstChild("BaseInner")
	if base == nil or not base:IsA("BasePart") then
		return false -- Sockel noch nicht gestreamt
	end
	local top = base.Position.Y + math.min(base.Size.X, base.Size.Y, base.Size.Z) / 2
	local _, yaw = portal:GetPivot():ToOrientation()
	-- 19.12.2026: Modell aus Blender, sonst das gebaute Ersatz-Modell
	local model = TMMesh.build(age) or TMModel.build()
	model:PivotTo(CFrame.new(base.Position.X, top, base.Position.Z) * CFrame.Angles(0, yaw, 0))
	model.Name = "Zeitmaschine_" .. age

	for _, d in model:GetDescendants() do
		if d:IsA("Model") and type(d:GetAttribute("Spin")) == "number" then
			local name = d.Name
			local group = if name == "SwirlSpin" or string.find(name, "^Hand") then "swirl"
				elseif name == "Crystal" then "power"
				else "always"
			table.insert(current.spins, {
				model = d, base = d:GetPivot(), speed = d:GetAttribute("Spin") :: number,
				axis = tostring(d:GetAttribute("Axis") or "Z"), angle = 0, group = group,
			})
		elseif d:IsA("BasePart") and d:GetAttribute("Swirl") == true then
			table.insert(current.looks, { part = d, color = d.Color, material = d.Material, group = groupOf(d) })
		elseif d:IsA("Light") then
			local parent = d.Parent
			table.insert(current.lights, { light = d, group = if parent then groupOf(parent) else "swirl" })
		elseif d:IsA("ParticleEmitter") and d.Name == "Sparkle" then
			table.insert(current.emitters, { emitter = d, group = "swirl" })
		end
	end

	-- Original ausblenden (auch Teile, die später hereinstreamen)
	for _, child in portal:GetChildren() do
		if not KEEP[child.Name] then
			hideBranch(child)
		end
	end
	table.insert(current.conns, portal.DescendantAdded:Connect(function(d: Instance)
		local node: Instance? = d
		while node and node.Parent ~= portal do
			node = node.Parent
		end
		if node and not KEEP[node.Name] then
			hideInstance(d)
		end
	end))

	local folder = Workspace:FindFirstChild("ZeitmaschineLokal")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "ZeitmaschineLokal"
		folder.Parent = Workspace
	end
	model.Parent = folder
	current.model = model
	current.portal = portal
	current.age = age
	applyLook()
	Reise.preload()
	return true
end

local function refresh()
	local state = localPlayer:GetAttribute(Cfg.attributes.state)
	local age = localPlayer:GetAttribute("Age")
	-- 19.12.2026 (Wunsch des Nutzers): erst mit 3 Rebirths UND besiegtem Eiszeit-Boss, vorher das normale Portal
	if state ~= "open" or type(age) ~= "string" then
		if current.model then
			clear()
		end
		return
	end
	if current.model and current.age == age and current.portal and current.portal.Parent then
		applyLook()
		return
	end
	clear()
	local portal = findPortal(age)
	if portal then
		build(age, portal)
	end
end

---------------------------------------------------------------------------
-- Animation
---------------------------------------------------------------------------

local accumulated = 0
local boost = 1 -- 19.12.2026: Faktor der Kamerafahrt (Reise), negativ = rückwärts
local function step(dt: number)
	local model = current.model
	if model == nil then
		return
	end
	accumulated += dt
	local frame = if Reise.active then 0 else 1 / Cfg.animateFps
	if accumulated < frame then
		return
	end
	local delta = accumulated
	accumulated = 0
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - model:GetPivot().Position).Magnitude > Cfg.animateWithin then
		return
	end
	for _, s in current.spins do
		local on = if s.group == "swirl" then current.swirlOn elseif s.group == "power" then current.powerOn else true
		local speed = if on then s.speed else (if s.group == "always" then s.speed * 0.25 else 0)
		if speed ~= 0 then
			s.angle = (s.angle + math.rad(speed) * boost * delta) % (math.pi * 2)
			local rot = if s.axis == "Y" then CFrame.Angles(0, s.angle, 0)
				elseif s.axis == "X" then CFrame.Angles(s.angle, 0, 0)
				else CFrame.Angles(0, 0, s.angle)
			s.model:PivotTo(s.base * rot)
		end
	end
end

---------------------------------------------------------------------------
-- Übergang beim Wechsel Lobby <-> Drachenwelt
---------------------------------------------------------------------------

local function flash()
	if Reise.active then
		return -- die Kamerafahrt hat ihren eigenen Übergang
	end
	local gui = localPlayer:FindFirstChild("PlayerGui")
	if gui == nil then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "TimeMachineFlash"
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 50
	screen.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromHex("#E0F8FF")
	frame.BackgroundTransparency = 0
	frame.BorderSizePixel = 0
	frame.Parent = screen
	screen.Parent = gui
	local tween = TweenService:Create(frame, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	tween.Completed:Connect(function()
		screen:Destroy()
	end)
	tween:Play()
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function TimeMachineController:Start()
	for _, name in { Cfg.attributes.state, "Age", "NextAgeOpen" } do
		localPlayer:GetAttributeChangedSignal(name):Connect(refresh)
	end
	localPlayer:GetAttributeChangedSignal(Cfg.attributes.world):Connect(flash)
	-- 19.12.2026: Server meldet die Reise, Kamerafahrt im Kind-Modul Reise
	localPlayer:GetAttributeChangedSignal(Cfg.attributes.trip):Connect(function()
		local setId = localPlayer:GetAttribute(Cfg.attributes.trip)
		if type(setId) == "string" and localPlayer:GetAttribute(Cfg.attributes.world) == nil then
			Reise.play({ set = setId, machine = current.model, portal = current.portal, setBoost = function(factor: number)
				boost = factor
			end })
		end
	end)
	RunService.RenderStepped:Connect(step)
	-- Portal kann später hereinstreamen: regelmässig nachsehen, solange es fehlt
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[TimeMachine] " .. tostring(err))
			end
			task.wait(if current.model then 3 else 1)
		end
	end)
end

return TimeMachineController
