--!strict
--[[
	LobbyController (Agent 27, Welle 3) – Client-Seite der Lobby.

	Für die UI-Controller:
	    LobbyController.onZone(zoneName, fn) -> () -> ()
	        fn(zoneName: string, zoneModel: Model?, info: { denied: boolean }?)
	        Wird aufgerufen, wenn der Spieler die ProximityPrompt der Zone auslöst (E, Tippen, Gamepad X).
	        Gibt eine Funktion zurück, die die Anmeldung wieder löst.
	        Zonen-Namen: "Portal_Trias", "Portal_Jura", "Portal_Kreide", "Portal_Eiszeit", "Battle", "Lab",
	        "Park", "Trade", "Shop", "VipLounge", "Leaderboards", "Lexicon".
	        Das Zonen-Model hat die Attribute Zone, DisplayName, ActionText, AccentColor und (Portale) PortalId.
	        Besonderheit "VipLounge": Der Server entscheidet. Besitzer des VIP-Passes werden direkt ins Haus
	        versetzt (kein Aufruf). Nur wer den Pass NICHT hat, löst `fn` aus (info.denied = true): dort das
	        Pass-Angebot (Shop) öffnen.
	    LobbyController.getNearZone(): string?   nächste Zone in Hinweis-Reichweite (oder nil)
	    LobbyController.notify(text)             kurzer Hinweis oben am Bildschirm (Toast)
	    LobbyController.setGuideHidden(hidden)       Wegweiser ganz aus (Tutorial mit eigenen Pfeilen, 13.12.2026)
	    LobbyController.setGuide(zoneName?, label?)  Wegweiser zu einer Zone oder "Egg:<EggId>" (Tutorial); nil = zurück zum Attribut

	Ohne angemeldete Funktion gibt es einfache Ersatz-Aktionen (nur wenn der Controller existiert):
	    Portal_* -> DrawUIController.open(portalId)    Battle -> BattleUIController.open()
	                (Eier statt Packs 09.12.2026: öffnet den Eier-Reiter des Shops für dieses Zeitalter, kein Portal-Fenster
	                und kein Gratis-Ziehen mehr; nur noch alte Lobby)
	    Park -> ParkController.visit(eigene UserId)    sonst: Hinweis "noch nicht verfügbar"

	Weitere Aufgaben:
	  - Hervorhebung (Highlight) der Station in Reichweite, bevor die Prompt erscheint
	  - Bestenlisten-Tafeln füllen (Boards.luau)
	  - Portal-Kugeln drehen (Tag LobbySwirl)
	  - Wegweiser (Pfeil + Text) zum ersten Portal, solange das Spieler-Attribut `LobbyGuide` gesetzt ist
	  - Server-Hinweise (Remote Lobby.Notice) als Toast anzeigen
	  - gesperrte Portale: Schleier, Schloss-Schild (PortalLocks.luau). Eier statt Packs 09.12.2026: Sperre und
	    Fortschritt aus dem Spieler-Attribut AgeProgress ("Erst nach dem Jura-Boss", Leiste T1 T2 T3 Boss) statt
	    WorldsUnlocked und Glücks-Schwellen
	  - Prompts mit Attribut LobbyAction (neue Lobby, z. B. "EggBuy", "AgeTravel") lässt dieser Controller liegen;
	    EggBuy hört der MenuController, AgeTravel der LobbyFxController

	Werte: src/shared/Config/Lobby.luau (`client`, `text`, `guide`)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript) :: any
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Lobby") :: ModuleScript) :: any
local Boards = require(script:WaitForChild("Boards") :: ModuleScript) :: any
local PortalLocks = require(script:WaitForChild("PortalLocks") :: ModuleScript) :: any

local player = Players.LocalPlayer

local LobbyController = {}

---------------------------------------------------------------------------
-- Zonen
---------------------------------------------------------------------------

--- Je Zonen-Name das Modell, das dem Spieler am nächsten steht. Die neue Map (MapNeu) hat jede Zone einmal
--- pro Zeitalter; `zoneLists` hält alle, `refreshZones` wählt daraus das nächste (siehe unten).
local zones: { [string]: Model } = {}
local zoneLists: { [string]: { Model } } = {}

local function registerZone(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local name = inst:GetAttribute("Zone")
	if type(name) == "string" then
		local list = zoneLists[name]
		if list == nil then
			list = {}
			zoneLists[name] = list
		end
		if table.find(list, inst) == nil then
			table.insert(list, inst)
		end
		if zones[name] == nil then
			zones[name] = inst
		end
	end
	-- Welten-Sperre (nur Portale mit Attribut PortalId)
	local ok, err = pcall(PortalLocks.add, inst)
	if not ok then
		warn(`[LobbyController] Portal-Sperre: {err}`)
	end
end

local function unregisterZone(inst: Instance)
	local name = inst:GetAttribute("Zone")
	if type(name) == "string" then
		local list = zoneLists[name]
		if list then
			local index = table.find(list, inst)
			if index then
				table.remove(list, index)
			end
		end
		if zones[name] == inst then
			zones[name] = if list then list[1] else nil
		end
	end
	pcall(PortalLocks.remove, inst)
end

local function anchorOf(model: Model): BasePart?
	local anchor = model:FindFirstChild("PromptAnchor")
	if anchor and anchor:IsA("BasePart") then
		return anchor
	end
	return model.PrimaryPart
end

--- Zonen-Model einer Prompt (nur Prompts mit Namen "ZonePrompt" in einem Model mit Attribut Zone).
local function zoneOfPrompt(prompt: ProximityPrompt): Model?
	if prompt.Name ~= Config.prompt.name then
		return nil
	end
	local node: Instance? = prompt.Parent
	while node and node ~= Workspace do
		if node:IsA("Model") and type(node:GetAttribute("Zone")) == "string" then
			return node
		end
		node = node.Parent
	end
	return nil
end

---------------------------------------------------------------------------
-- Hinweis (Toast)
---------------------------------------------------------------------------

local toastFrame: Frame? = nil
local toastLabel: TextLabel? = nil
local toastToken = 0

local function ensureToast(): (Frame, TextLabel)
	if toastFrame and toastLabel and toastFrame.Parent then
		return toastFrame, toastLabel
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "LobbyNotice"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- Regel: Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39. Lobby-Hinweise gehören zu den Menüs
	-- (über DinoMenus = 10). Fehler-Runde 07.12.2026: vorher 60 (lag über Zieh- und Kampf-UI).
	gui.DisplayOrder = 12
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Toast"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0.16, 0)
	frame.Size = UDim2.new(0.9, 0, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(Config.client.toast.width, math.huge)
	limit.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Name = "Pop"
	scale.Parent = frame
	local style = require(script.Parent.Parent.UIStyle.Theme)

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = style.fonts.text
	label.TextSize = math.round(24 * ((require(script.Parent.Parent.UI.NoticeScale) :: any) :: number))
	label.TextWrapped = true
	label.TextColor3 = style.colors.text
	local stroke = Instance.new("UIStroke")
	stroke.Color = style.colors.outline
	stroke.Thickness = 2.6
	stroke.Parent = label
	label.Parent = frame

	toastFrame = frame
	toastLabel = label
	return frame, label
end

local function showToast(text: string)
	local frame, label = ensureToast()
	toastToken += 1
	local token = toastToken
	label.Text = text
	-- 19.12.2026 (Wunsch des Nutzers: Meldungen höher; vorher fest bei 16 % der Höhe): ganz oben, aber unter einer
	-- sichtbaren Ansage und unter dem Meldungsstapel (UI/Kit, ToastContainer).
	local playerGui = player:WaitForChild("PlayerGui")
	local inset = game:GetService("GuiService"):GetGuiInset().Y
	local y = inset - (require(script.Parent.Parent.UI.TopLift) :: any).get() + 6
	local toasts = playerGui:FindFirstChild("DinoToasts")
	local stack = if toasts then toasts:FindFirstChild("ToastContainer", true) else nil
	if stack and stack:IsA("GuiObject") and stack.AbsoluteSize.Y > 1 then
		y = math.max(y, stack.AbsolutePosition.Y + stack.AbsoluteSize.Y + inset + 6)
	elseif playerGui:GetAttribute("DinosaurrMeteorHeadline") or playerGui:GetAttribute("DinosaurrAnnouncementActive")
		or playerGui:GetAttribute("DinosaurrPortalGuide") then
		y = math.max(y, (tonumber(playerGui:GetAttribute("DinosaurrMeteorInset")) or 60) + inset + 6)
	end
	frame.Position = UDim2.new(0.5, 0, 0, y)
	frame.Visible = true
	local pop = frame:FindFirstChild("Pop") :: UIScale
	pop.Scale = 0.84
	TweenService:Create(pop, TweenInfo.new(0.19, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(Config.client.toast.seconds, function()
		if token == toastToken then
			frame.Visible = false
		end
	end)
end

function LobbyController.notify(text: string)
	showToast(text)
end

---------------------------------------------------------------------------
-- Anmeldung der UI-Controller (onZone) und Ersatz-Aktionen
---------------------------------------------------------------------------

local handlers: { [string]: { (zoneName: string, zone: Model?, info: any?) -> () } } = {}

function LobbyController.onZone(zoneName: string, fn: (zoneName: string, zone: Model?, info: any?) -> ()): () -> ()
	assert(type(zoneName) == "string", "LobbyController.onZone: zoneName muss ein Text sein")
	assert(type(fn) == "function", "LobbyController.onZone: fn muss eine Funktion sein")
	local list = handlers[zoneName]
	if not list then
		list = {}
		handlers[zoneName] = list
	end
	table.insert(list, fn)
	return function()
		local l = handlers[zoneName]
		if l then
			local index = table.find(l, fn)
			if index then
				table.remove(l, index)
			end
		end
	end
end

--- Ruft `controller.fnName(...)` eines anderen Controllers auf, falls er existiert (verzögert geladen).
local function callController(controllerName: string, fnName: string, ...: any): boolean
	local folder = script.Parent
	local module = if folder then folder:FindFirstChild(controllerName) else nil
	if not module or not module:IsA("ModuleScript") then
		return false
	end
	local ok, controller = pcall(require, module)
	if not ok or type(controller) ~= "table" then
		return false
	end
	local fn = (controller :: any)[fnName]
	if type(fn) ~= "function" then
		return false
	end
	local callOk, err = pcall(fn, ...)
	if not callOk then
		warn(`[LobbyController] {controllerName}.{fnName} fehlgeschlagen: {err}`)
	end
	return true
end

local function fallback(zoneName: string, zone: Model?)
	local portalId = if zone then zone:GetAttribute("PortalId") else nil
	if type(portalId) == "string" then
		if not callController("DrawUIController", "open", portalId) then
			showToast(Config.text.noHandler)
		end
	elseif zoneName == "Battle" then
		if not callController("BattleUIController", "open") then
			showToast(Config.text.noHandler)
		end
	elseif zoneName == "Park" then
		if not callController("ParkController", "visit", player.UserId) then
			showToast(Config.text.noHandler)
		end
	elseif zoneName == "VipLounge" then
		-- Hinweis kam schon vom Server (Lobby.Notice)
		return
	else
		showToast(Config.text.noHandler)
	end
end

local function dispatch(zoneName: string, zone: Model?, info: any?)
	local list = handlers[zoneName]
	if list and #list > 0 then
		for _, fn in table.clone(list) do
			task.spawn(function()
				local ok, err = pcall(fn, zoneName, zone, info)
				if not ok then
					warn(`[LobbyController] Zone {zoneName}: Handler fehlgeschlagen: {err}`)
				end
			end)
		end
		return
	end
	fallback(zoneName, zone)
end

local function onPromptTriggered(prompt: ProximityPrompt, who: Player)
	if who ~= player then
		return
	end
	-- Prompts mit LobbyAction (VIP-Tor, VIP-Ausgang) entscheidet der Server
	if prompt:GetAttribute("LobbyAction") ~= nil then
		return
	end
	local zone = zoneOfPrompt(prompt)
	if not zone then
		return
	end
	local name = zone:GetAttribute("Zone")
	if type(name) == "string" then
		dispatch(name, zone, nil)
	end
end

local function onNotice(payload: any)
	if type(payload) ~= "table" then
		return
	end
	if type(payload.message) == "string" then
		showToast(payload.message)
	end
	if payload.denied == true and type(payload.zone) == "string" then
		dispatch(payload.zone, zones[payload.zone], { denied = true })
	end
end

---------------------------------------------------------------------------
-- Hervorhebung beim Nähern
---------------------------------------------------------------------------

local nearZone: string? = nil
local highlight: Highlight? = nil
local pulse: Tween? = nil

local function clearHighlight()
	if pulse then
		pulse:Cancel()
		pulse = nil
	end
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
end

local function setNearZone(name: string?)
	if name == nearZone and (name == nil or (highlight ~= nil and highlight.Parent ~= nil)) then
		return
	end
	clearHighlight()
	nearZone = name
	if not name then
		return
	end
	-- 12.12.2026 (Wunsch des Nutzers): Fusions-Maschine und Zeitalter-Portal leuchten in der Nähe nicht mehr auf
	if name == "Lab" or name == "AgePortal" then
		return
	end
	local model = zones[name]
	if not model then
		return
	end
	local accent = model:GetAttribute("AccentColor")
	local color = if typeof(accent) == "Color3" then accent else Color3.new(1, 1, 1)
	local cfg = Config.client.highlight
	local h = Instance.new("Highlight")
	h.Name = "LobbyHighlight"
	h.Adornee = model
	h.FillColor = color
	h.FillTransparency = cfg.fillTransparency
	h.OutlineColor = Color3.new(1, 1, 1)
	h.OutlineTransparency = cfg.outlineTransparency
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	highlight = h
	pulse = TweenService:Create(
		h,
		TweenInfo.new(cfg.pulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ FillTransparency = cfg.fillPulse }
	)
	pulse:Play()
end

local function getRoot(): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

--- Wählt je Zonen-Name das nächste Modell (mehrere Zeitalter haben dieselben Zonen-Namen).
local function refreshZones()
	local root = getRoot()
	if not root then
		return
	end
	for name, list in zoneLists do
		if #list > 1 then
			local best: Model? = nil
			local bestDistance = math.huge
			for _, model in list do
				local anchor = if model.Parent then anchorOf(model) else nil
				if anchor then
					local distance = (anchor.Position - root.Position).Magnitude
					if distance < bestDistance then
						best = model
						bestDistance = distance
					end
				end
			end
			if best then
				zones[name] = best
			end
		end
	end
end

local function updateNearest()
	local root = getRoot()
	if not root then
		setNearZone(nil)
		return
	end
	refreshZones()
	local best: string? = nil
	local bestDistance: number = Config.client.hintDistance
	for name, model in zones do
		if model.Parent then
			local anchor = anchorOf(model)
			if anchor then
				local distance = (anchor.Position - root.Position).Magnitude
				if distance < bestDistance then
					best = name
					bestDistance = distance
				end
			end
		end
	end
	setNearZone(best)
end

--- Auto-Öffnen (10.12.2026, Wunsch des Nutzers: nahe am Kämpfen-Schild der Arena öffnet sich das Kampf-Fenster
--- von selbst, ohne Taste). Je Zone aus Config.client.autoOpen: beim Betreten des Radius `enter` einmal wie die
--- Prompt auslösen; erst nach Verlassen über `leave` wieder scharf. Wer schon im Radius startet, löst nichts aus.
local autoArmed: { [string]: boolean } = {}
local function updateAutoOpen()
	local root = getRoot()
	local list = Config.client.autoOpen
	if not root or type(list) ~= "table" then
		return
	end
	for name, radius in list do
		local model = zones[name]
		local anchor = if model and model.Parent then anchorOf(model) else nil
		if anchor then
			local distance = (anchor.Position - root.Position).Magnitude
			if distance <= radius.enter then
				if autoArmed[name] == true then
					dispatch(name, model, { auto = true })
				end
				autoArmed[name] = false
			elseif distance >= radius.leave then
				autoArmed[name] = true
			elseif autoArmed[name] == nil then
				autoArmed[name] = false
			end
		end
	end
end

function LobbyController.getNearZone(): string?
	return nearZone
end

---------------------------------------------------------------------------
-- Wegweiser zum ersten Portal (neue Spieler)
---------------------------------------------------------------------------

type Guide = {
	root: BasePart,
	anchor: BasePart,
	label: string,
	parts: { Instance },
}

local guide: Guide? = nil
local guideNoticeShown = false
-- Tutorial (TutorialController): Wegweiser von aussen, hat Vorrang vor dem Attribut. Siehe LobbyController.setGuide.
local guideOverride: { zone: string, label: string? }? = nil

local function removeGuide()
	if guide then
		for _, inst in guide.parts do
			inst:Destroy()
		end
		guide = nil
	end
end

--- 12.12.2026 (Tutorial: "geh zum ersten Ei"): Ziel "Egg:<EggId>" = Kauf-Punkt (Teil "EggPrompt" mit Attribut
--- EggId) dieses Eis, das dem Spieler am nächsten steht (jedes Zeitalter hat eine Kopie der Eier-Tribüne).
--- Fehlt er (noch nicht geladen), zeigt der Pfeil zum Eier-Shop (Zone EGG_FALLBACK_ZONE).
local EGG_FALLBACK_ZONE = "Shop"
local eggMarkers: { [string]: { BasePart } } = {}
local eggsScannedAt = -math.huge

local function scanEggMarkers(eggId: string): { BasePart }
	-- 19.12.2026: ganze Karte höchstens alle 3 s durchsuchen, dann gleich für alle Eier
	if os.clock() - eggsScannedAt < 3 then
		return {}
	end
	eggsScannedAt = os.clock()
	table.clear(eggMarkers)
	local map = Workspace:FindFirstChild("MapNeu") or Workspace
	for _, inst in map:GetDescendants() do
		if inst.Name == "EggPrompt" and inst:IsA("BasePart") then
			local id = inst:GetAttribute("EggId")
			if type(id) == "string" then
				eggMarkers[id] = eggMarkers[id] or {}
				table.insert(eggMarkers[id], inst)
			end
		end
	end
	return eggMarkers[eggId] or {}
end

local function eggAnchor(eggId: string, root: BasePart?): BasePart?
	if root == nil then
		return nil
	end
	local list = eggMarkers[eggId]
	local stale = list == nil or #list == 0
	if not stale then
		for _, part in list :: { BasePart } do
			if part.Parent == nil then
				stale = true
				break
			end
		end
	end
	if stale then
		list = scanEggMarkers(eggId)
	end
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, part in list :: { BasePart } do
		local distance = (part.Position - root.Position).Magnitude
		if distance < bestDistance then
			best = part
			bestDistance = distance
		end
	end
	return best
end

--- 13.12.2026: Tutorial zeigt eigene Pfeile (TutorialController/Arrow); solange aus, kein Wegweiser von hier.
local guideHidden = false

local function updateGuide()
	if guideHidden then
		removeGuide()
		return
	end
	local target = player:GetAttribute(Config.guide.attribute)
	local labelText: string = Config.text.guideLabel
	local override = guideOverride
	if override then
		target = override.zone
		labelText = override.label or labelText
	end
	if type(target) ~= "string" then
		removeGuide()
		return
	end
	refreshZones()
	local anchor: BasePart? = nil
	if string.sub(target, 1, 4) == "Egg:" then
		anchor = eggAnchor(string.sub(target, 5), getRoot())
		if anchor == nil then
			target = EGG_FALLBACK_ZONE
		end
	end
	if anchor == nil then
		local model = zones[target]
		anchor = if model then anchorOf(model) else nil
	end
	local root = getRoot()
	if not anchor or not root then
		removeGuide()
		return
	end
	local distance = (anchor.Position - root.Position).Magnitude
	if distance < Config.guide.hideDistance or distance > Config.guide.maxDistance then
		removeGuide()
		return
	end
	if guide and guide.root == root and guide.anchor == anchor and guide.label == labelText and root.Parent ~= nil then
		return
	end
	removeGuide()

	local color: Color3 = Config.guide.color
	local att0 = Instance.new("Attachment")
	att0.Name = "LobbyGuideStart"
	att0.Position = Vector3.new(0, -2.6, 0)
	att0.Parent = root
	local att1 = Instance.new("Attachment")
	att1.Name = "LobbyGuideEnd"
	att1.Parent = anchor

	local beam = Instance.new("Beam")
	beam.Name = "LobbyGuideBeam"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new(color)
	beam.Width0 = 0.8
	beam.Width1 = 0.8
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new(0.35)
	beam.Segments = 1
	beam.Parent = att0

	local board = Instance.new("BillboardGui")
	board.Name = "LobbyGuideLabel"
	board.Size = UDim2.fromOffset(210, 45)
	board.StudsOffset = Vector3.new(0, 10, 0)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Adornee = anchor
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBlack
	text.Text = labelText
	text.TextColor3 = color
	text.TextStrokeColor3 = Color3.fromRGB(20, 20, 28)
	text.TextStrokeTransparency = 0.1
	text.TextScaled = true
	text.TextWrapped = true
	text.Parent = board
	board.Parent = anchor

	guide = { root = root, anchor = anchor, label = labelText, parts = { att0, att1, board } }

	-- Mit Tutorial-Wegweiser zeigt das Tutorial seinen eigenen Hinweis.
	if not guideNoticeShown and override == nil then
		guideNoticeShown = true
		showToast(Config.text.guideNotice)
	end
end

--[[
	Tutorial (TutorialController): Wegweiser (Pfeil + Text) zur Zone `zoneName` zeigen, z. B. "Battle",
	oder zu einem Ei: "Egg:Trias_1" (nächster Kauf-Punkt dieses Eis, 12.12.2026).
	Hat Vorrang vor dem Spieler-Attribut `LobbyGuide`. `label` = Text über der Zone (Standard: Config.text.guideLabel).
	setGuide(nil) gibt den Wegweiser wieder an das Attribut zurück.
]]
--- 13.12.2026: Wegweiser ganz aus (true) oder wieder an (false). Das Tutorial hat eigene Pfeile am Boden.
function LobbyController.setGuideHidden(hidden: boolean)
	guideHidden = hidden == true
	updateGuide()
end

function LobbyController.setGuide(zoneName: string?, label: string?)
	if type(zoneName) == "string" and zoneName ~= "" then
		guideOverride = { zone = zoneName, label = if type(label) == "string" then label else nil }
	else
		guideOverride = nil
	end
	updateGuide()
end

---------------------------------------------------------------------------
-- Portal-Kugeln (kreisen in der Portalfläche)
---------------------------------------------------------------------------

type Swirl = { part: BasePart, base: CFrame, phase: number }

local swirls: { [BasePart]: Swirl } = {}

local function addSwirl(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local phase = inst:GetAttribute("SwirlPhase")
	swirls[inst] = { part = inst, base = inst.CFrame, phase = if type(phase) == "number" then phase else 0 }
end

local function animateSwirls()
	local cfg = Config.client.swirl
	local camera = Workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else nil
	local t = os.clock()
	for part, swirl in swirls do
		if part.Parent == nil then
			swirls[part] = nil
		elseif cameraPosition == nil or (swirl.base.Position - cameraPosition).Magnitude < cfg.distance then
			local a = t * cfg.speed + swirl.phase
			part.CFrame = swirl.base
				* CFrame.new(math.cos(a) * cfg.radiusX, math.sin(a * 1.3) * cfg.radiusY, 0)
				* CFrame.Angles(t * cfg.spin, t * cfg.spin * 0.7, 0)
		end
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function LobbyController:Start()
	-- Zonen (auch bei Streaming: Tag-Signale)
	CollectionService:GetInstanceAddedSignal("LobbyZone"):Connect(registerZone)
	CollectionService:GetInstanceRemovedSignal("LobbyZone"):Connect(unregisterZone)
	for _, inst in CollectionService:GetTagged("LobbyZone") do
		registerZone(inst)
	end

	-- Portal-Kugeln
	CollectionService:GetInstanceAddedSignal("LobbySwirl"):Connect(addSwirl)
	CollectionService:GetInstanceRemovedSignal("LobbySwirl"):Connect(function(inst: Instance)
		if inst:IsA("BasePart") then
			swirls[inst] = nil
		end
	end)
	for _, inst in CollectionService:GetTagged("LobbySwirl") do
		addSwirl(inst)
	end

	ProximityPromptService.PromptTriggered:Connect(onPromptTriggered)

	-- Server-Hinweise
	task.spawn(function()
		local ok, remote = pcall(Net.event, "Lobby", "Notice")
		if ok then
			(remote :: RemoteEvent).OnClientEvent:Connect(onNotice)
		else
			warn("[LobbyController] Remote Lobby.Notice nicht gefunden (LobbyService fehlt?).")
		end
	end)

	-- Wegweiser reagiert sofort auf das Attribut
	player:GetAttributeChangedSignal(Config.guide.attribute):Connect(updateGuide)

	-- Takt: Abstand zu Zonen und Wegweiser; pro Frame: Portal-Kugeln
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		animateSwirls()
		elapsed += dt
		if elapsed >= Config.client.hintInterval then
			elapsed = 0
			updateNearest()
			updateAutoOpen()
			updateGuide()
		end
	end)

	Boards.start(Net, Config)

	-- Gesperrte Portale sichtbar machen (Attribut AgeProgress, Eier statt Packs 09.12.2026)
	local okLocks, errLocks = pcall(PortalLocks.start)
	if not okLocks then
		warn(`[LobbyController] Portal-Sperre nicht gestartet: {errLocks}`)
	end
end

return LobbyController
