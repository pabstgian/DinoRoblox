--!nonstrict
--[[
	DragonFlight – eigener Flug des Drachen-Schlittens (nur Client). Aufgerufen vom ChristmasRideController; Werte: `fly` im
	Eintrag DragonSleigh (Config/ChristmasRides), Grenzen: RideBounds, sichtbarer Schleier: RideVeil.

	Lenken wie immer (Tastatur, Stick, Handy). Steigen/Sinken: Leertaste / C, Gamepad R2 / L2, Handy: zwei Knöpfe im HUD
	(ChristmasHudController ruft DragonFlight.press auf). Höhe bleibt zwischen fly.low und fly.high über dem Platz.

	    local flight = DragonFlight.start(root, def, parent, phone)
	    flight:step(dt, moving, speed)     je Bild; speed = Tempo aus dem Fahr-System
	    flight:stop()
	    DragonFlight.press(1 | -1 | 0)     Knopf am Handy: steigen, sinken, loslassen
]]

local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Bounds = require(script.Parent:WaitForChild("RideBounds"))
local RideVeil = require(script.Parent:WaitForChild("RideVeil"))

local DragonFlight = {}
DragonFlight.__index = DragonFlight

local KEYS = {
	Up = { Enum.KeyCode.Space, Enum.KeyCode.ButtonR2 },
	Down = { Enum.KeyCode.C, Enum.KeyCode.ButtonL2 },
}
local touch = 0

function DragonFlight.press(direction)
	touch = direction
end

function DragonFlight.start(root, def, parent, phone)
	touch = 0
	local fly = def.fly
	local attachment = Instance.new("Attachment")
	attachment.Name = "DragonFlight"
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.ForceLimitsEnabled = false
	mover.VectorVelocity = Vector3.zero
	mover.Parent = root

	local context = Instance.new("InputContext")
	context.Name = "DragonFlightInputs"
	local actions = {}
	for name, keys in KEYS do
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Parent = context
		actions[name] = action
	end
	context.Parent = Players.LocalPlayer

	return setmetatable({
		root = root, fly = fly, attachment = attachment, mover = mover, context = context, actions = actions,
		veil = RideVeil.new(parent, phone), flat = Vector3.zero, height = fly.start, rise = 0, time = 0,
		humanoid = root.Parent:FindFirstChildOfClass("Humanoid"),
	}, DragonFlight)
end

function DragonFlight:step(dt, moving, speed)
	local root, fly = self.root, self.fly
	dt = math.min(dt, 0.1)
	self.time += dt
	local position = root.Position
	local area = Bounds.areaAt(position)
	-- vorwärts, wohin die Drachen schauen; ohne Eingabe langsam ausgleiten
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local wish = if moving and look.Magnitude > 0.01 then look.Unit * speed else Vector3.zero
	self.flat = self.flat:Lerp(wish, 1 - math.exp(-(if moving then 4.5 else 2.2) * dt))
	if area then
		self.flat = Bounds.steer(area, position, self.flat)
	end
	-- Höhe
	local press = touch
	if UserInputService:GetFocusedTextBox() == nil then
		press += (if self.actions.Up:GetState() then 1 else 0) - (if self.actions.Down:GetState() then 1 else 0)
	end
	press = math.clamp(press, -1, 1)
	self.rise += (press * fly.climb - self.rise) * (1 - math.exp(-6 * dt))
	self.height = math.clamp(self.height + self.rise * dt, fly.low, fly.high)
	local vertical = 0
	if area then
		local feet = position.Y - self.humanoid.HipHeight - root.Size.Y / 2 - area.origin.Y
		local goal = self.height + math.sin(self.time * 1.7) * 0.35
		vertical = math.clamp((goal - feet) * 3, -fly.climb * 1.6, fly.climb * 1.6)
	end
	self.mover.VectorVelocity = Vector3.new(self.flat.X, vertical, self.flat.Z)
	self.veil:update(area, position, dt)
end

function DragonFlight:stop()
	touch = 0
	self.veil:destroy()
	self.context:Destroy()
	self.mover:Destroy()
	self.attachment:Destroy()
end

return DragonFlight
