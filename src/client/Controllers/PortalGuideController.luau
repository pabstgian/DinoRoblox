--!strict
--[[
	PortalGuideController – kleines Tutorial nach einem Boss-Sieg: "Lauf in das riesige Portal" (13.12.2026, Wunsch des
	Nutzers: "Sobald man den ersten Boss besiegt hat, ... dass man in das riesige Portal laufen sollte").

	Sichtbar, solange:
	  - das Portal des aktuellen Zeitalters für den Spieler offen ist (Attribut NextAgeOpen, MapService),
	  - im nächsten Zeitalter noch kein Trainer besiegt ist (Attribut AgeProgress, AgeService),
	  - das grosse Tutorial fertig ist (TutorialController.isActive() = false) und man nicht kämpft.
	Dann: Pfeil am Boden und über dem Portal (TutorialController/Arrow, Ziel "zone:Travel", seit 21.12.2026 das Reise-Schild) und eine kleine Tafel.
	19.12.2026 (Wunsch des Nutzers): steht die Zeitmaschine (Attribut TimeMachine = "open": 3 Rebirths und Eiszeit-Boss),
	sagt die Tutorial-Tafel rechts kurz "Nächste Welt offen!", mit Pfeilen am Boden zur Zeitmaschine. Weg, sobald man
	einmal in der Drachenwelt war (bis zum nächsten Öffnen bzw. Beitritt). Texte: Config/TimeMachine guide*.

	Wer durch das Portal reist, ist im neuen Zeitalter (dort ist dessen Portal noch zu): Hinweis weg. Nach jedem
	weiteren Boss kommt er wieder, bis man im neuen Zeitalter den ersten Trainer besiegt.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)

local Eggs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript) :: any

local TimeMachine = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("TimeMachine") :: ModuleScript) :: any

local AgeNames = require(ReplicatedStorage.Shared.Config:WaitForChild("AgeNames") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local Theme = Kit.Theme
local NOTICE_SCALE: number = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any

local SETTINGS = {
	title = "%s unlocked!",
	body = "Go to the Travel sign and choose your new arena.",
	arrowLabel = "Travel",
	-- 21.12.2026 (Wunsch des Nutzers): zweiter Teil, sobald das neue Zeitalter am Schild gewählt ist
	gateBody = "Your portal is open. Walk into it!",
	gateLabel = "Walk in!",
	refreshSeconds = 0.5,
}

local PortalGuideController = {}

local arrow: any = nil
local tutorial: any = nil
local panel: Frame? = nil
local headline: TextLabel? = nil
local notice: Frame? = nil
local destination: string? = nil
local instruction: TextLabel? = nil
--- Zeitalter, in denen der Spieler in dieser Sitzung schon war: der Hinweis dorthin ist erledigt.
local visited: { [string]: boolean } = {}
local shown = false
local tutorialView: any = nil
local machineShown = false
--- true, sobald der Spieler seit dem Öffnen der Zeitmaschine in der Drachenwelt war (Hinweis erledigt).
local machineUsed = false

local function loadModule(parent: Instance, name: string): any
	local module = parent:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end

local function progressOf(age: string): number
	local raw = localPlayer:GetAttribute("AgeProgress")
	if type(raw) ~= "string" then
		return 0
	end
	for entry in string.gmatch(raw, "[^,]+") do
		local id, value = string.match(entry, "^%s*([^:]+):(%d+)")
		if id == age then
			return tonumber(value) or 0
		end
	end
	return 0
end

local function nextAgeOf(age: string): string?
	local index = table.find(Eggs.ageOrder, age)
	return if index then Eggs.ageOrder[index + 1] else nil
end

--- Zeitalter, in das der Hinweis führt, oder nil (kein Hinweis).
local function targetAge(): string?
	local here = localPlayer:GetAttribute("Age")
	if type(here) == "string" then
		visited[here] = true
	end
	-- BattleViewOpen: das Kampf-Ergebnis steht noch auf dem Bildschirm
	if localPlayer:GetAttribute("NextAgeOpen") ~= true or localPlayer:GetAttribute("InBattle") == true
		or localPlayer:GetAttribute("BattleViewOpen") == true then
		return nil
	end
	if tutorial and type(tutorial.isActive) == "function" and tutorial.isActive() then
		return nil
	end
	local current = localPlayer:GetAttribute("Age")
	if type(current) ~= "string" then
		return nil
	end
	local nextAge = nextAgeOf(current)
	if nextAge == nil or visited[nextAge] or progressOf(nextAge) > 0 then
		return nil
	end
	return nextAge
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "PortalGuide"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 8
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Der Wegweiser teilt sich die obere Mitte mit Warnungen. Der Pfeil bleibt unabhängig.
	local function updateVisibility()
		screen.Enabled = playerGui:GetAttribute("DinosaurrOverlayQuiet") ~= true
			and playerGui:GetAttribute("DinosaurrMeteorHeadline") ~= true
			and playerGui:GetAttribute("DinosaurrAnnouncementActive") ~= true
			and playerGui:GetAttribute("DinosaurrDrawInset") == nil
			and playerGui:GetAttribute("DinosaurrEggPreview") ~= true
		playerGui:SetAttribute("DinosaurrPortalGuide", screen.Enabled and shown)
	end
	for _, attr in { "DinosaurrOverlayQuiet", "DinosaurrMeteorHeadline", "DinosaurrEggPreview",
		"DinosaurrAnnouncementActive", "DinosaurrDrawInset" } do
		playerGui:GetAttributeChangedSignal(attr):Connect(updateVisibility)
	end
	updateVisibility()
	screen.Parent = playerGui
	local holder: Frame = Kit.new("Frame", {
		Name = "Panel", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10), Visible = false,
	}, screen)
	holder:GetPropertyChangedSignal("Visible"):Connect(updateVisibility)
	local device = Kit.new("UIScale", { Name = "DeviceScale" }, holder)
	local card: Frame = Kit.new("Frame", {
		Name = "Portal", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white, corner = 14,
		stroke = { color = Theme.colors.outline, thickness = 3 },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
	}, holder)
	Kit.new("UIShadow", {
		Color = Theme.colors.dim, Transparency = 0.44,
		Offset = UDim2.fromOffset(0, 4), BlurRadius = UDim.new(0, 9),
	}, card)
	Kit.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Theme.colors.white,
		Thickness = 1.5, Transparency = 0.8,
	}, card)
	local header: Frame = Kit.new("Frame", {
		Name = "Header", Size = UDim2.fromScale(1, 0.42), ZIndex = 2,
		BackgroundColor3 = Theme.colors.white, corner = 14, gradient = Theme.families.blue,
	}, card)
	local corners = header:FindFirstChildOfClass("UICorner") :: UICorner
	corners.BottomLeftRadius = UDim.new()
	corners.BottomRightRadius = UDim.new()
	Kit.studs(header, 310, 38, Theme.studs.headerTransparency, 1, 14)
	Kit.new("Frame", {
		Name = "Separator", Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.colors.outline, ZIndex = 2,
	}, header)
	local title: TextLabel = Kit.text({
		Name = "Destination", font = "title", size = 21, TextScaled = true, TextWrapped = false,
		Position = UDim2.new(0.19, 0, 0, 4), Size = UDim2.new(0.81, -8, 1, -9),
		textStroke = 2, ZIndex = 3,
	}, header)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 22 }, title)
	local body = Kit.text({
		Name = "Instruction", text = SETTINGS.body, size = 16,
		Position = UDim2.new(0.19, 0, 0.42, 3), Size = UDim2.new(0.81, -8, 0.58, -8),
		TextScaled = true, TextWrapped = true, textStroke = 1.5, ZIndex = 3,
	}, card)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 17 }, body)
	local medal = Kit.new("Frame", {
		Name = "Medal", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.065, 0.5), Size = UDim2.fromScale(0.22, 0.78),
		BackgroundColor3 = Theme.colors.white, corner = Theme.corner.round,
		gradient = Theme.families.amber, stroke = { color = Theme.colors.outline, thickness = 3 }, ZIndex = 4,
	}, card)
	Kit.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = Theme.colors.white,
		Thickness = 2, Transparency = 0.42,
	}, medal)
	Kit.icon("trophy", 52, medal, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.88, 0.88), Rotation = -10, ZIndex = 5,
	})
	local function layout()
		local viewport = screen.AbsoluteSize
		if viewport.X < 1 or viewport.Y < 1 then return end
		local s = Theme.computeScale(viewport, Kit.isTouch())
		local compact = Theme.isCompact(viewport / s)
		local width = if compact then 250 else 316
		holder.Size = UDim2.fromOffset(width, if compact then 72 else 90)
		device.Scale = math.min(s, viewport.X * 0.82 / width) * NOTICE_SCALE
		-- 19.12.2026: in die freie Mitte der Roblox-Leiste (UI/TopLift)
		local TopLift = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript) :: any
		holder.Position = UDim2.new(0.5, 0, 0, 10 - TopLift.get())
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	panel, notice, headline, instruction = holder, card, title, body
end

local function setLobbyGuideHidden(hidden: boolean)
	local lobby = loadModule(script.Parent, "LobbyController")
	if lobby and type(lobby.setGuideHidden) == "function" then
		pcall(lobby.setGuideHidden, hidden)
	end
end

local function show(age: string)
	local frame, card, title = panel, notice, headline
	if not frame or not card or not title then
		return
	end
	if destination ~= age then
		destination = age
		title.Text = string.format(SETTINGS.title, AgeNames.of(age))
	end
	if not shown then
		shown = true
		frame.Visible = true
		Kit.fx.pop(card, 0.75, 0.25)
		setLobbyGuideHidden(true)
	end
	-- erst zum Reise-Schild, nach der Wahl ins Portal auf dem Sockel
	local chosen = localPlayer:GetAttribute("TravelTarget") == "age:" .. age
	local text = if chosen then SETTINGS.gateBody else SETTINGS.body
	if instruction and instruction.Text ~= text then
		instruction.Text = text
		Kit.fx.pop(card, 0.88, 0.2)
	end
	if arrow and type(arrow.setTarget) == "function" then
		pcall(arrow.setTarget, if chosen then "gate" else "zone:Travel", if chosen then SETTINGS.gateLabel else SETTINGS.arrowLabel)
	end
end

local function hide()
	if not shown then
		return
	end
	shown = false
	if panel then
		panel.Visible = false
	end
	-- Pfeil nur wegnehmen, wenn das grosse Tutorial ihn nicht gerade braucht
	if arrow and type(arrow.setTarget) == "function" and not (tutorial and tutorial.isActive and tutorial.isActive()) then
		pcall(arrow.setTarget, nil)
		setLobbyGuideHidden(false)
	end
end

--- 19.12.2026: Soll der Hinweis zur Zeitmaschine stehen?
local function machineWanted(): boolean
	if localPlayer:GetAttribute(TimeMachine.attributes.state) ~= "open" then
		machineUsed = false
		return false
	end
	if localPlayer:GetAttribute(TimeMachine.attributes.world) ~= nil then
		machineUsed = true
	end
	if machineUsed or localPlayer:GetAttribute("InBattle") == true or localPlayer:GetAttribute("BattleViewOpen") == true then
		return false
	end
	return not (tutorial and type(tutorial.isActive) == "function" and tutorial.isActive())
end

local function showMachine()
	local text = TimeMachine.text
	if not machineShown then
		machineShown = true
		setLobbyGuideHidden(true)
	end
	if arrow and type(arrow.setTarget) == "function" then
		pcall(arrow.setTarget, "zone:Travel", text.guideLabel)
	end
	local distance = if arrow and type(arrow.distance) == "function" then arrow.distance() else nil
	-- im Park oder weit weg (andere Welt): keine Tafel
	local near = distance ~= nil and distance < 700
	if tutorialView then
		if near then
			local meters = math.floor((distance :: number) / 2 + 0.5) * 2
			tutorialView.render({
				key = `TimeMachine|{meters}`,
				stepIndex = 1,
				stepCount = 1,
				stepText = text.guideStep,
				family = "amber",
				icon = "special",
				title = text.guideTitle,
				body = text.guideBody,
				progress = { value = math.clamp(1 - (distance :: number) / 120, 0.05, 1), max = 1, text = `{meters} m` },
				buttons = {},
				canSkip = false,
				rewardHint = nil,
			})
		end
		tutorialView.setPanelVisible(near)
	end
end

local function hideMachine()
	if not machineShown then
		return
	end
	machineShown = false
	if tutorial and type(tutorial.isActive) == "function" and tutorial.isActive() then
		return -- das grosse Tutorial benutzt Tafel und Pfeil selbst
	end
	if tutorialView then
		tutorialView.setPanelVisible(false)
	end
	if arrow and type(arrow.setTarget) == "function" then
		pcall(arrow.setTarget, nil)
	end
	setLobbyGuideHidden(false)
end

function PortalGuideController:Start()
	local controllers = script.Parent
	local tutorialFolder = controllers:FindFirstChild("TutorialController")
	tutorial = loadModule(controllers, "TutorialController")
	arrow = if tutorialFolder then loadModule(tutorialFolder, "Arrow") else nil
	tutorialView = if tutorialFolder then loadModule(tutorialFolder, "View") else nil
	build()
	task.spawn(function()
		while true do
			local okMachine, wanted = pcall(machineWanted)
			if okMachine and wanted then
				hide()
				local okShow, err = pcall(showMachine)
				if not okShow then
					warn(`[PortalGuide] Zeitmaschine: {err}`)
				end
			else
				hideMachine()
				local ok, age = pcall(targetAge)
				if ok and age ~= nil and localPlayer:GetAttribute(TimeMachine.attributes.state) ~= "open" then
					show(age)
				else
					hide()
				end
			end
			task.wait(SETTINGS.refreshSeconds)
		end
	end)
end

return PortalGuideController
