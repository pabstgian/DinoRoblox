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
local Kit = require(script.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)

local Eggs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Eggs") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer

local SETTINGS = {
	title = "%s freigeschaltet!",
	body = "Lauf durch das riesige Portal, um dorthin zu reisen.",
	arrowLabel = "Portal",
	refreshSeconds = 0.5,
}

local PortalGuideController = {}

local arrow: any = nil
local tutorial: any = nil
local panel: Frame? = nil
local notice: any = nil
local destination: string? = nil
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
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	local holder: Frame = Kit.new("Frame", {
		Name = "Panel", AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.48, 0), Visible = false,
	}, screen)
	local device = Kit.new("UIScale", { Name = "DeviceScale" }, holder)
	local function layout()
		local viewport = screen.AbsoluteSize
		if viewport.X < 1 or viewport.Y < 1 then return end
		local s = Kit.Theme.computeScale(viewport, Kit.isTouch())
		local compact = Kit.Theme.isCompact(viewport / s)
		local width = if compact then 258 else 306
		holder.Size = UDim2.fromOffset(width, 116)
		device.Scale = math.min(s, viewport.X * 0.85 / width)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	panel = holder
	notice = Kit.notice(holder, 21, 17)
end

local function show(age: string)
	local frame = panel
	if frame == nil then
		return
	end
	if destination ~= age then
		destination = age
		notice.set(string.format(SETTINGS.title, age), SETTINGS.body, "trophy", Kit.Theme.families.blue)
	end
	if not shown then
		shown = true
		frame.Visible = true
		Kit.fx.pop(notice.card, 0.75, 0.25)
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
