--!strict
--[[
	SprintController – Sprinten mit Shift (10.12.2026).

	Input Action System: InputContext "SprintInputs" > InputAction "Sprint" (Bool) mit Bindungen LeftShift,
	RightShift und Gamepad-L3 (Stick drücken). Solange gehalten: schneller laufen und Sicht leicht weiter.
	Der Baum wird beim Start unter dem LocalPlayer angelegt (das Projekt hält alles im Code, Rojo), nicht im Editor.

	Shift-Lock ist dafür in StarterPlayer ausgeschaltet (EnableMouseLockOption = false), sonst liegt Shift doppelt.
	Hinweis: Roblox empfiehlt für neue Spiele die Character Controller Library (Avatar-Einstellungen > Bewegung);
	bis dahin ändert dieser Controller nur Humanoid.WalkSpeed des eigenen Charakters.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SETTINGS = {
	--- Lauftempo beim Sprinten (Standard 16)
	sprintSpeed = 26,
	--- Sicht beim Sprinten: so viel Grad mehr, Übergang in Sekunden
	fovBoost = 8,
	fovTime = 0.25,
	keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3 },
}

local SprintController = {}

local player = Players.LocalPlayer
local sprinting = false
local baseSpeed: number? = nil
local baseFov: number? = nil
local fovTween: Tween? = nil

local function humanoid(): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function setFov(boost: boolean)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	if baseFov == nil then
		baseFov = camera.FieldOfView
	end
	if fovTween then
		fovTween:Cancel()
	end
	local target = (baseFov :: number) + (if boost then SETTINGS.fovBoost else 0)
	local tween = TweenService:Create(camera, TweenInfo.new(SETTINGS.fovTime, Enum.EasingStyle.Quad), { FieldOfView = target })
	fovTween = tween
	tween:Play()
end

local function apply(on: boolean)
	local hum = humanoid()
	if hum == nil or hum.Health <= 0 then
		on = false
	end
	if on == sprinting then
		return
	end
	sprinting = on
	if hum then
		if on then
			baseSpeed = hum.WalkSpeed
			hum.WalkSpeed = math.max(SETTINGS.sprintSpeed, hum.WalkSpeed)
		elseif baseSpeed then
			-- Nur zurücksetzen, wenn niemand sonst das Tempo inzwischen geändert hat
			if math.abs(hum.WalkSpeed - math.max(SETTINGS.sprintSpeed, baseSpeed)) < 0.01 then
				hum.WalkSpeed = baseSpeed
			end
			baseSpeed = nil
		end
	end
	setFov(on)
	if not on then
		baseFov = nil
	end
end

function SprintController:Start()
	local context = Instance.new("InputContext")
	context.Name = "SprintInputs"
	local action = Instance.new("InputAction")
	action.Name = "Sprint"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	for _, key in SETTINGS.keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	context.Parent = player

	action.Pressed:Connect(function()
		apply(true)
	end)
	action.Released:Connect(function()
		apply(false)
	end)
	player.CharacterAdded:Connect(function()
		sprinting = false
		baseSpeed = nil
		if baseFov then
			local camera = Workspace.CurrentCamera
			if camera then
				camera.FieldOfView = baseFov
			end
			baseFov = nil
		end
	end)
end

return SprintController
