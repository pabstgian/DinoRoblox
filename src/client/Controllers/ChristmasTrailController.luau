--!nonstrict
--[[
	ChristmasTrailController – Weihnachts-Spur (Shop-Ding "Trail", 21.12.2026): Schneeflocken und kleine bunte Lichter hinter
	allen laufenden Begleitern eines Spielers. Für alle sichtbar, bleibt nach dem Event.

	Schaut nur die fertigen Modelle in Workspace.CompanionModels an (CompanionController, Attribut OwnerUserId) und hängt zwei
	Partikel-Quellen an "Root". Sie laufen nur, wenn der Dino sich bewegt und nah genug ist. Ein/aus: Attribut "XmasTrailOff".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Christmas = require(Shared:WaitForChild("Config"):WaitForChild("Christmas"))
local Rides = require(Shared.Config:WaitForChild("ChristmasRides"))
local DeviceMode = require(Shared:WaitForChild("Modules"):WaitForChild("DeviceMode"))
local Models = require(Shared.Modules:WaitForChild("ChristmasModels"))

local SETTINGS = {
	interval = 0.2,
	minSpeed = 2.5,
	--- Abstand zur Kamera, höchstens so viele Dinos gleichzeitig, Teilchen je Sekunde (Schnee, Lichter)
	desktop = { distance = 110, max = 12, snow = 14, lights = 7 },
	phone = { distance = 55, max = 5, snow = 7, lights = 4 },
}

local ChristmasTrailController = {}
local trails = {} -- [Model] = { snow, lights, last }

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LockedToPart = false
	for key, value in props do
		e[key] = value
	end
	e.Parent = parent
	return e
end

--- Quelle hinter dem Dino. Breite und Höhe richten sich nach dem Modell.
function ChristmasTrailController.attach(model)
	local root = model.PrimaryPart
	if root == nil then
		return nil
	end
	local size = model:GetExtentsSize()
	local width = math.clamp(math.min(size.X, size.Z), 1, 6)
	local source = Instance.new("Attachment")
	source.Name = "ChristmasTrail"
	source.Position = Vector3.new(0, math.clamp(size.Y * 0.35, 0.8, 5), math.max(size.X, size.Z) * 0.32)
	source.Parent = root
	local big = math.clamp(width / 3, 0.6, 1.5)
	local spread = Vector2.new(70, 70)
	local colors = {}
	for i, color in Models.lights do
		table.insert(colors, ColorSequenceKeypoint.new((i - 1) / (#Models.lights - 1), color))
	end
	return {
		source = source,
		last = root.Position,
		snow = emitter(source, {
			Texture = "rbxasset://textures/particles/SquareParticle.png", Color = ColorSequence.new(Color3.new(1, 1, 1)), LightEmission = 0.35, LightInfluence = 0.3,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26 * big), NumberSequenceKeypoint.new(1, 0.12 * big) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(1, 1.7), Speed = NumberRange.new(0.6, 2 * big), SpreadAngle = spread, Acceleration = Vector3.new(0, -1.6, 0),
			Rotation = NumberRange.new(0, 90), RotSpeed = NumberRange.new(-120, 120),
		}),
		lights = emitter(source, {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(colors), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 0.7 * big), NumberSequenceKeypoint.new(1, 0.25 * big) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.1), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(0.4, 1.4 * big), SpreadAngle = spread, Acceleration = Vector3.new(0, -0.8, 0),
		}),
	}
end

local function remove(model)
	local trail = trails[model]
	trails[model] = nil
	if trail then
		trail.source:Destroy()
	end
end

local function wants(model)
	local userId = model:GetAttribute("OwnerUserId")
	local owner = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	return owner ~= nil and owner:GetAttribute(Christmas.ownedPrefix .. "Trail") == true and owner:GetAttribute(Rides.trailOffAttribute) ~= true
end

local function update(folder, dt)
	local limits = if DeviceMode.isPhone() then SETTINGS.phone else SETTINGS.desktop
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	-- Modelle, die in den Pool zurück sind oder den Besitzer gewechselt haben
	for model in table.clone(trails) do
		if model.Parent ~= folder or not wants(model) then
			remove(model)
		end
	end
	local active = 0
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and model.PrimaryPart and wants(model) then
			local trail = trails[model]
			if trail == nil then
				trail = ChristmasTrailController.attach(model)
				trails[model] = trail
			end
			local position = model.PrimaryPart.Position
			local speed = (position - trail.last).Magnitude / dt
			trail.last = position
			local on = speed > SETTINGS.minSpeed and active < limits.max and (position - eye).Magnitude < limits.distance
			if on then
				active += 1
				trail.snow.Rate, trail.lights.Rate = limits.snow, limits.lights
			end
			trail.snow.Enabled, trail.lights.Enabled = on, on
		end
	end
end

function ChristmasTrailController:Start()
	local folder = Workspace:WaitForChild("CompanionModels", 60)
	if folder == nil then
		return
	end
	while true do
		local dt = task.wait(SETTINGS.interval)
		local ok, err = pcall(update, folder, dt)
		if not ok then
			warn(`[ChristmasTrail] {err}`)
			task.wait(5)
		end
	end
end

return ChristmasTrailController
