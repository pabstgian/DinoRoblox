--!strict
--[[
	TimeMachineController – baut für den lokalen Spieler das Tor, das er am Reise-Schild gewählt hat (21.12.2026, Wunsch
	des Nutzers; bis dahin ersetzte er das Zeitalter-Portal fest durch die Zeitmaschine). Nur Optik; prüfen und reisen tut
	der Server (Services/TravelMenuService, TimeMachineService).

	Quelle: Spieler-Attribut TravelTarget (Config/Travel): "age:<Zeitalter>" = Portal dieses Zeitalters (Vorlage in
	ReplicatedStorage.ReiseTore), "sky:<Zeitalter>" = Zeitmaschine (Shared/TimeMachineMesh, Ersatz TimeMachineModel).
	Es steht auf dem Sockel des Ortes, an dem der Spieler gerade ist (Workspace.ReiseSchilder, Attribute Place und
	GateFrame). Aufbau und Abbau: Kind-Modul Tor. Animation nur in der Nähe (Config.animateWithin), gedrosselt
	(Config.animateFps). Beim Ortswechsel: kurzer heller Übergang; erste Reise in die Drachenwelt: Kamerafahrt (Reise).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Travel: any = require(ConfigFolder:WaitForChild("Travel") :: ModuleScript)
local TMModel: any = require(Shared:WaitForChild("TimeMachineModel") :: ModuleScript)
local TMMesh: any = require(Shared:WaitForChild("TimeMachineMesh") :: ModuleScript)
local Reise: any = require(script:WaitForChild("Reise") :: ModuleScript)
local Tor: any = require(script:WaitForChild("Tor") :: ModuleScript)
-- Weihnachten: im Stamm des Christbaums steht ein eigenes Winter-Portal (Baum.gatePortal). Wird ein Ziel gewählt,
-- verschwindet der Baum (Baum.showTree) und das richtige Tor baut sich in voller Grösse auf (22.12.2026).
local Baum: any = require(Shared:WaitForChild("Modules"):WaitForChild("ChristmasLobby") :: ModuleScript)

local localPlayer = Players.LocalPlayer

local TimeMachineController = {}

--- 22.12.2026 (Wunsch des Nutzers): im Christbaum ist immer ein Portal zu sehen. Ohne gewähltes Ziel steht dort das Portal
--- dieses Ortes; wer hineingeht, bekommt das Reise-Fenster. Nach der Wahl verschwindet der Baum, das richtige Tor baut
--- sich auf und der Server reist wie bisher.
local IDLE = "baum"
local askedInside = false

type Gate = { id: string, key: string, tor: any, sign: Model?, started: number, fitted: boolean }
local current: Gate? = nil
--- Alte Tore, die gerade verschwinden.
local leaving: { { tor: any, started: number } } = {}

local function sound(key: string, volume: number?, pitch: number?)
	local module = (script.Parent :: Instance):FindFirstChild("SoundController")
	if module and module:IsA("ModuleScript") then
		pcall(function()
			(require(module) :: any).play(key, { volume = volume, pitch = pitch })
		end)
	end
end

--- Ort des Spielers als Ziel-ID (gleiche Regel wie der Server).
local function whereIs(): string
	local sea = localPlayer:GetAttribute(Travel.seaAttribute)
	if type(sea) == "string" then
		return "sea:" .. sea
	end
	local sky = localPlayer:GetAttribute("DrachenweltAge")
	if localPlayer:GetAttribute(Cfg.attributes.world) ~= nil and type(sky) == "string" then
		return "sky:" .. sky
	end
	return "age:" .. tostring(localPlayer:GetAttribute("Age"))
end

local function findSign(key: string): Model?
	local folder = Workspace:FindFirstChild(Travel.signs)
	if folder then
		for _, sign in folder:GetChildren() do
			if sign:IsA("Model") and sign:GetAttribute("Place") == key then
				return sign
			end
		end
	end
	return nil
end

--- In der Unterwasserwelt steht das Kraken-Portal schon da: dort nur Blitze, Ringe und Licht (Name: SeaWorldController).
local function inSea(key: string): boolean
	return string.sub(key, 1, 4) == "sea:"
end

local function createModel(place: any): Model?
	if place.kind == "sky" then
		return TMMesh.build(place.age) or TMModel.build()
	end
	local store = ReplicatedStorage:FindFirstChild(Travel.templates)
	local template = if store then store:FindFirstChild(place.id) else nil
	return if template then template:Clone() :: Model else nil
end

local function localFolder(): Folder
	local folder = Workspace:FindFirstChild("ReiseTorLokal")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "ReiseTorLokal"
		folder.Parent = Workspace
	end
	return folder :: Folder
end

--- `quick`: sofort weg (man ist schon woanders), sonst schrumpft es.
local function drop(quick: boolean)
	local gate = current
	if gate == nil then
		return
	end
	current = nil
	if quick then
		gate.tor.destroy()
	else
		table.insert(leaving, { tor = gate.tor, started = os.clock() })
	end
end

local function refresh()
	if Reise.active then
		return -- die Kamerafahrt benutzt das Tor noch
	end
	local key = whereIs()
	local target = localPlayer:GetAttribute(Travel.attribute)
	local chosen = type(target) == "string" and target ~= key and Travel.byId[target] ~= nil
	local fitted = Baum.treeAt == key and not chosen -- kleines Zier-Portal im Stamm
	if fitted then
		target = IDLE
	end
	Baum.showTree(not chosen)
	local gate = current
	if gate and gate.id == target and gate.key == key and gate.fitted == fitted then
		return
	end
	if gate then
		drop(gate.key ~= key or gate.fitted ~= fitted)
	end
	local idle = target == IDLE
	local place = if idle then Travel.byId[key] elseif type(target) == "string" then Travel.byId[target] else nil
	if place == nil or target == key then
		return
	end
	local sign = findSign(key)
	local frame = if sign then sign:GetAttribute("GateFrame") else nil
	local store = if idle then ReplicatedStorage:FindFirstChild(Travel.templates) else nil
	local own = if store then store:FindFirstChild(key) else nil -- das alte Portal dieses Ortes
	local model = if typeof(frame) ~= "CFrame" then nil elseif inSea(key) then Instance.new("Model")
		elseif fitted then Baum.gatePortal(UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
		elseif idle then (if own then own:Clone() :: Model else nil) else createModel(place)
	if model == nil then
		return
	end
	model.Name = "Tor_" .. place.kind .. "_" .. place.age
	local tor = Tor.new(model, frame, place.glow, localFolder(), Travel.build.seconds, if inSea(key) then nil elseif idle then Travel.text.title else place.name)
	current = { id = if idle then IDLE else place.id, key = key, tor = tor, sign = sign, started = os.clock(), fitted = fitted }
	if idle then
		askedInside = true -- wer beim Aufbau schon darin steht, wird nicht gleich gefragt
		tor.step(math.huge)
		return
	end
	sound("whoosh", 1, 0.75)
	sound("eggSparkle", 0.9)
	if place.kind == "sky" then
		Reise.preload()
	end
end

---------------------------------------------------------------------------
-- Animation
---------------------------------------------------------------------------

--- Leeres Portal im Baum: beim Hineingehen einmal das Reise-Fenster öffnen (nicht im Kampf).
local function askTravel(gate: Gate)
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local frame = if gate.sign then gate.sign:GetAttribute("GateFrame") else nil
	if root == nil or not root:IsA("BasePart") or typeof(frame) ~= "CFrame" then
		return
	end
	local at, area = frame:PointToObjectSpace(root.Position), Travel.enter
	local inside = math.abs(at.X) < area.x and math.abs(at.Z) < area.z and at.Y > -2 and at.Y < area.height
	if inside == askedInside then
		return
	end
	askedInside = inside
	if inside and localPlayer:GetAttribute("InBattle") ~= true and localPlayer:GetAttribute("BattleViewOpen") ~= true then
		task.spawn(function()
			(require((script.Parent :: Instance):WaitForChild("MenuController") :: ModuleScript) :: any).open("Travel")
		end)
	end
end

local accumulated = 0
local boost = 1 -- 19.12.2026: Faktor der Kamerafahrt (Reise), negativ = rückwärts
local function step(dt: number)
	local now = os.clock()
	for i = #leaving, 1, -1 do
		local entry = leaving[i]
		local k = 1 - (now - entry.started) / Travel.build.removeSeconds
		if k <= 0 then
			entry.tor.destroy()
			table.remove(leaving, i)
		else
			entry.tor.leave(k)
		end
	end
	local gate = current
	if gate == nil then
		return
	end
	local tor = gate.tor
	if not tor.done then
		if tor.step(now - gate.started) then
			sound("eggImpact", 0.8)
		end
		return
	end
	if gate.id == IDLE then
		askTravel(gate)
	end
	accumulated += dt
	local frame = if Reise.active then 0 else 1 / Cfg.animateFps
	if accumulated < frame then
		return
	end
	local delta = accumulated
	accumulated = 0
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - tor.model:GetPivot().Position).Magnitude > Cfg.animateWithin then
		return
	end
	for _, s in tor.spins do
		s.angle = (s.angle + s.speed * boost * delta) % (math.pi * 2)
		local rot = if s.axis == "Y" then CFrame.Angles(0, s.angle, 0)
			elseif s.axis == "X" then CFrame.Angles(s.angle, 0, 0)
			else CFrame.Angles(0, 0, s.angle)
		s.model:PivotTo(s.base * rot)
	end
end

---------------------------------------------------------------------------
-- Heller Übergang beim Reisen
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
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ClipToDeviceSafeArea = false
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
	local lastPlace = whereIs()
	local function onChange()
		refresh()
	end
	--- Alter und Drachenwelt ändern sich im gleichen Moment: ein Übergang reicht.
	local function onPlace()
		task.defer(function()
			local place = whereIs()
			if place ~= lastPlace then
				lastPlace = place
				flash()
			end
			refresh()
		end)
	end
	localPlayer:GetAttributeChangedSignal(Travel.attribute):Connect(onChange)
	for _, name in { "Age", Cfg.attributes.world, "DrachenweltAge", Travel.seaAttribute } do
		localPlayer:GetAttributeChangedSignal(name):Connect(onPlace)
	end
	-- 19.12.2026: Server meldet die Reise, Kamerafahrt im Kind-Modul Reise
	localPlayer:GetAttributeChangedSignal(Cfg.attributes.trip):Connect(function()
		local setId = localPlayer:GetAttribute(Cfg.attributes.trip)
		local gate = current
		if type(setId) == "string" and localPlayer:GetAttribute(Cfg.attributes.world) == nil and gate then
			-- Weihnachten: für die Fahrt auch Geschenke und Hütte wegräumen (der Baum ist schon weg)
			local christmas = Baum.treeAt == gate.key
			if christmas then
				Baum.hide(true)
			end
			gate.tor.step(math.huge)
			Reise.play({ set = setId, machine = gate.tor.model, portal = gate.sign, setBoost = function(factor: number)
				boost = factor
			end })
			if christmas then
				Baum.hide(false)
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
	-- nach der Kamerafahrt aufräumen; Karte und Schilder können später da sein als das Attribut
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[TimeMachine] " .. tostring(err))
			end
			task.wait(1)
		end
	end)
end

return TimeMachineController
