--!nonstrict
--[[
	DragonFlight – eigener Flug des Drachen-Schlittens (nur Client). Aufgerufen vom ChristmasRideController; Werte: `fly` im
	Eintrag DragonSleigh (Config/ChristmasRides), Grenzen: RideBounds, sichtbarer Schleier: RideVeil.

	Lenken wie immer (Tastatur, Stick, Handy). Steigen/Sinken: Leertaste / C, Gamepad R2 / L2, Handy: zwei Knöpfe im HUD
	(ChristmasHudController ruft DragonFlight.press auf). Decke: fly.high über dem Platz.

	Hindernisse (21.12.2026, Wunsch des Nutzers: überall hinkommen): kurze Strahlen von oben messen, wie hoch es unter dem
	Schlitten, unter den Drachen und in Flugrichtung ist. Er hebt sich von selbst darüber (fly.low Luft), wird davor nur so
	langsam wie nötig und sinkt danach wieder auf die gewählte Höhe.

	    local flight = DragonFlight.start(root, def, parent, phone)
	    flight:step(dt, moving, speed)     je Bild; speed = Tempo aus dem Fahr-System
	    flight:stop()
	    DragonFlight.press(1 | -1 | 0)     Knopf am Handy: steigen, sinken, loslassen
]]

local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Bounds = require(script.Parent:WaitForChild("RideBounds"))
local RideVeil = require(script.Parent:WaitForChild("RideVeil"))

local DragonFlight = {}
DragonFlight.__index = DragonFlight

local KEYS = {
	Up = { Enum.KeyCode.Space, Enum.KeyCode.ButtonR2 },
	Down = { Enum.KeyCode.C, Enum.KeyCode.ButtonL2 },
}
local touch = 0

--- Messpunkte { vorne, seitlich }: Schlitten und die zwei Drachen; danach so weit voraus in Flugrichtung
local UNDER = { { 0, 0 }, { 9.6, -4.5 }, { 9.6, 4.5 }, { 14, 0 } }
local AHEAD = { 20, 30, 42 }
--- Was sich bewegt, zählt nicht als Hindernis
local LOOSE = { "CompanionModels", "FallendeGeschenke" }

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

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local self = setmetatable({
		root = root, fly = fly, attachment = attachment, mover = mover, context = context, actions = actions,
		veil = RideVeil.new(parent, phone), flat = Vector3.zero, height = fly.start, rise = 0, time = 0,
		humanoid = root.Parent:FindFirstChildOfClass("Humanoid"),
		params = params, parent = parent, skip = {}, nextLook = 0, nextFilter = 0, floor = 0, limit = math.huge,
	}, DragonFlight)
	return self
end

--- Höchster Punkt über dem Platz an einer Stelle (Studs), 0 = nichts da. Unsichtbare Zonen zählen nicht.
function DragonFlight:top(area, x, z)
	local high = self.fly.high + 12
	local from = Vector3.new(x, area.origin.Y + high, z)
	for _ = 1, 5 do
		local hit = Workspace:Raycast(from, Vector3.new(0, -high - 4, 0), self.params)
		if hit == nil then
			return 0
		end
		local part = hit.Instance
		if part:IsA("Terrain") or part.Transparency < 0.9 or part.CanCollide then
			return hit.Position.Y - area.origin.Y
		end
		table.insert(self.skip, part)
		self.params:AddToFilter(part)
	end
	return 0
end

--- Hindernisse messen: self.floor = so hoch muss er mindestens (ohne Luft), self.limit = höchstens so schnell
function DragonFlight:look(area, now, feet, forward, moving)
	if now >= self.nextFilter then
		-- Figuren und Begleiter wechseln, darum jede Sekunde neu
		self.nextFilter = now + 1
		local list = { self.parent }
		for _, player in Players:GetPlayers() do
			table.insert(list, player.Character)
		end
		for _, name in LOOSE do
			table.insert(list, Workspace:FindFirstChild(name))
		end
		if #self.skip > 300 then
			self.skip = {}
		end
		table.move(self.skip, 1, #self.skip, #list + 1, list)
		self.params.FilterDescendantsInstances = list
	end
	local position = self.root.Position
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local floor, limit = 0, math.huge
	for _, spot in UNDER do
		local at = position + forward * spot[1] + right * spot[2]
		floor = math.max(floor, self:top(area, at.X, at.Z))
	end
	if floor + self.fly.low - feet > 3 then
		limit = 6 -- steht schon vor etwas Hohem: erst steigen
	end
	if moving then
		for _, distance in AHEAD do
			local at = position + forward * distance
			local top = self:top(area, at.X, at.Z)
			local need = top + self.fly.low - feet
			if need > 0 then
				floor = math.max(floor, top)
				limit = math.min(limit, math.max(self.fly.auto * 0.85 * (distance - 14) / need, 6))
			end
		end
	end
	self.floor, self.limit = floor, limit
end

function DragonFlight:step(dt, moving, speed)
	local root, fly = self.root, self.fly
	dt = math.min(dt, 0.1)
	self.time += dt
	local position = root.Position
	local area = Bounds.areaAt(position)
	-- vorwärts, wohin die Drachen schauen; ohne Eingabe langsam ausgleiten
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local feet = 0
	if area then
		feet = position.Y - self.humanoid.HipHeight - root.Size.Y / 2 - area.origin.Y
		if self.time >= self.nextLook then
			self.nextLook = self.time + 0.07
			self:look(area, self.time, feet, look, moving)
		end
	end
	local wish = if moving then look * math.min(speed, self.limit) else Vector3.zero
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
	if area then
		-- von der wirklichen Höhe aus weiter, auch wenn er gerade über einem Hindernis schwebt
		if press > 0 then
			self.height = math.max(self.height, feet)
		elseif press < 0 then
			self.height = math.min(self.height, feet)
		end
	end
	self.height = math.clamp(self.height + self.rise * dt, fly.low, fly.high)
	local vertical = 0
	if area then
		local over = self.floor + fly.low
		local goal = math.min(math.max(self.height, over), fly.high) + math.sin(self.time * 1.7) * 0.35
		vertical = math.clamp((goal - feet) * 3.2, -fly.climb * 1.2, if over > self.height then fly.auto else fly.climb * 1.3)
		-- weich an- und abschwellen
		self.lift = (self.lift or 0) + (vertical - (self.lift or 0)) * (1 - math.exp(-9 * dt))
		vertical = self.lift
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
