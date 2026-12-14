--!strict
--[[
	PortalGuideController – kleines Tutorial nach einem Boss-Sieg: "Lauf in das riesige Portal" (13.12.2026, Wunsch des
	Nutzers: "Sobald man den ersten Boss besiegt hat, ... dass man in das riesige Portal laufen sollte").

	Sichtbar, solange:
	  - das Portal des aktuellen Zeitalters für den Spieler offen ist (Attribut NextAgeOpen, MapService),
	  - im nächsten Zeitalter noch kein Trainer besiegt ist (Attribut AgeProgress, AgeService),
	  - das grosse Tutorial fertig ist (TutorialController.isActive() = false) und man nicht kämpft.
	Dann: Pfeil am Boden und über dem Portal (TutorialController/Arrow, Ziel "zone:AgePortal") und eine kleine Tafel.
	Wer durch das Portal reist, ist im neuen Zeitalter (dort ist dessen Portal noch zu): Hinweis weg. Nach jedem
	weiteren Boss kommt er wieder, bis man im neuen Zeitalter den ersten Trainer besiegt.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Eggs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer

local SETTINGS = {
	title = "Neues Zeitalter offen!",
	body = "Lauf in das riesige Portal und reise nach %s.",
	arrowLabel = "Portal",
	refreshSeconds = 0.5,
}

local PortalGuideController = {}

local arrow: any = nil
local tutorial: any = nil
local gui: ScreenGui? = nil
local panel: Frame? = nil
local bodyLabel: TextLabel? = nil
local shown = false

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
	if localPlayer:GetAttribute("NextAgeOpen") ~= true or localPlayer:GetAttribute("InBattle") == true then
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
	if nextAge == nil or progressOf(nextAge) > 0 then
		return nil
	end
	return nextAge
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "PortalGuide"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 8
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = screen

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -12, 0.48, 0)
	frame.Size = UDim2.fromOffset(290, 96)
	frame.BackgroundColor3 = Color3.fromRGB(214, 244, 226)
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(176, 92, 255)
	stroke.Thickness = 3
	stroke.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 8)
	pad.Parent = frame
	frame.Parent = screen
	panel = frame

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 28)
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 22
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextStrokeTransparency = 0
	title.TextStrokeColor3 = Color3.fromRGB(90, 40, 140)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "🌀 " .. SETTINGS.title
	title.Parent = frame

	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 30)
	body.Size = UDim2.new(1, 0, 0, 52)
	body.Font = Enum.Font.FredokaOne
	body.TextSize = 17
	body.TextColor3 = Color3.fromRGB(40, 50, 60)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = ""
	body.Parent = frame
	bodyLabel = body
end

local function show(age: string)
	local frame = panel
	if frame == nil then
		return
	end
	local body = bodyLabel
	if body then
		body.Text = string.format(SETTINGS.body, age)
	end
	if not shown then
		shown = true
		frame.Visible = true
		local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Scale = 0.6
		scale.Parent = frame
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if arrow and type(arrow.setTarget) == "function" then
			pcall(arrow.setTarget, "zone:AgePortal", SETTINGS.arrowLabel)
		end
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
	end
end

function PortalGuideController:Start()
	local controllers = script.Parent
	local tutorialFolder = controllers:FindFirstChild("TutorialController")
	tutorial = loadModule(controllers, "TutorialController")
	arrow = if tutorialFolder then loadModule(tutorialFolder, "Arrow") else nil
	build()
	task.spawn(function()
		while true do
			local ok, age = pcall(targetAge)
			if ok and age ~= nil then
				show(age)
			else
				hide()
			end
			task.wait(SETTINGS.refreshSeconds)
		end
	end)
end

return PortalGuideController
