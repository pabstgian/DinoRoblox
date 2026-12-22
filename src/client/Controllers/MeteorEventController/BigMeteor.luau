--!nonstrict
--[[
	MeteorEventController/BigMeteor – Meteore, Einschläge und Krater des Meteoritenschauers (15.12.2026). Nur Optik, lokal.

	    BigMeteor.run({ position, impactIn, fallSeconds, endsAt, quiet, onImpact, craterSize })
	        Beute-Meteor: Warnring am Boden, grosser Meteor im Anflug, voller Einschlag, Krater mit Feuer, Rauch und Licht
	    BigMeteor.decor({ x, z, topY, impactIn, fallSeconds, endsAt, size, rock, offset, quiet })
	        Deko-Meteor (ohne Beute): leichter Anflug, Einschlag und Krater je nach Abstand zur Kamera einfacher
	    BigMeteor.crater(ground, endsAt, opts)   nur der Krater (später Beitritt). opts: size, normal, fx ("full"|"lite"|"none"), cheap
	    BigMeteor.streak(target)                 kleiner Meteor in der Ferne (Stimmung während der Vorwarnung)
	    BigMeteor.pickup(position)               Lichtblitz, wenn jemand die Beute holt

	Krater: Mesh aus Blender (ReplicatedStorage.MeteorAssets.MeteorCrater, tools/modelgen/crater.py, Asset 81508311269033,
	2,7 Einheiten Durchmesser, Rand blendet über die Textur weich in den Boden aus). Weit weg (Settings.meshDistance) oder ohne
	Vorlage: einfacher Krater aus zwei Scheiben (glüht trotzdem). Alles verschwindet bei endsAt.
	Abstufung nach Abstand zur Kamera, damit 200+ Einschläge in 2 Minuten flüssig bleiben (Settings.*Distance).
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Meteor = require(script.Parent.Parent:WaitForChild("ShopFxController"):WaitForChild("Meteor"))
local UserInputService = game:GetService("UserInputService")
local Cfg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MeteorEvent"))

--- 16.12.2026 (Wunsch des Nutzers: Meteore leuchten): Leucht-Werte aus Config/MeteorEvent glow.
local function glow(key, default)
	local g = Cfg.glow
	local v = if type(g) == "table" then g[key] else nil
	return if type(v) == "number" then v else default
end

--- 16.12.2026 (Wunsch des Nutzers: "Partikel sollen natürlich aussehen, feine Goldpartikel"): Farbe und Grösse aller
--- Funken. Klein, hell-golden, glühen langsam aus (wird orange und durchsichtig), leicht unterschiedlich gross.
local GOLD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 205)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 208, 95)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 135, 45)),
})
local GOLD_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.65, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
local function goldSize(size)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size, size * 0.5), NumberSequenceKeypoint.new(1, 0) })
end

local BigMeteor = {}

BigMeteor.Settings = {
	startOffset = Vector3.new(-320, 600, 220),
	rockSize = 20,
	craterSize = 30,
	craterFadeSeconds = 3,
	meshDiameter = 2.7, -- Durchmesser des Krater-Meshs (Einheiten der Vorlage)
	meshBottom = 0.015, -- so tief (Mesh-Einheiten) liegt der Mesh-Ursprung unter dem Boden
	meshDistance = 420, -- weiter weg: einfacher Krater
	fxDistance = 300, -- Rauch und Glut am Deko-Krater nur so nah
	nearDistance = 360, -- Deko-Einschlag mit Licht, Ring, mehr Partikeln
	debrisDistance = 220,
	soundDistance = 1000,
	flashDistance = 110, -- weisser Bildschirm-Blitz nur bei so nahen Beute-Einschlägen
	shakeSeconds = 1.6,
	shakeDegrees = 4.5,
	shakeNear = 120,
	shakeMax = 600,
}
local S = BigMeteor.Settings

local TEX = {
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	sparkles = "rbxasset://textures/particles/sparkles_main.dds",
}

local SoundController = nil
task.defer(function()
	local ok, module = pcall(function()
		return require(script.Parent.Parent:WaitForChild("SoundController", 10))
	end)
	if ok then
		SoundController = module
	end
end)

--- reach (Studs) = bis dahin volle Lautstärke. Ohne den Wert ist ein Ton in der Welt schon ab 10 Studs leise.
local function playSound(key, parent, volume, pitch, reach)
	if SoundController and type(SoundController.play) == "function" then
		local ok, sound = pcall(SoundController.play, key, { parent = parent, volume = volume, pitch = pitch })
		if ok and typeof(sound) == "Instance" and sound:IsA("Sound") then
			if reach then
				sound.RollOffMinDistance = reach
			end
			return sound
		end
	end
	return nil
end

--- 22.12.2026 (Wunsch des Nutzers): im Regen hört man nicht jeden Einschlag und nicht jedes Pfeifen. Mindestabstand in
--- Sekunden je Art; ferne Deko-Meteore schlagen still ein.
local SOUND_GAP = { full = 1.3, near = 3.5, whistle = 2.5 }
local lastImpactSound, lastWhistle = -math.huge, -math.huge
local function mayImpactSound(tier)
	local gap = SOUND_GAP[tier]
	local now = os.clock()
	if gap == nil or now - lastImpactSound < gap then
		return false
	end
	lastImpactSound = now
	return true
end

local function fxFolder()
	local folder = Workspace:FindFirstChild("MeteorEventFx")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "MeteorEventFx"
		folder.Parent = Workspace
	end
	return folder
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" then
			p[key] = value
		end
	end
	return p
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for key, value in props do
		e[key] = value
	end
	e.Parent = parent
	return e
end

--- Flache Scheibe: Durchmesser d, Dicke h, Lage cf (Oberseite zeigt nach cf.UpVector).
local function discAt(name, cf, d, h, color, material, transparency)
	return part({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, d, d),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
		Transparency = transparency or 0,
	})
end

local function disc(name, p, d, h, color, material, transparency)
	return discAt(name, CFrame.new(p), d, h, color, material, transparency)
end

local function seconds(endsAt)
	return math.max((tonumber(endsAt) or 0) - Workspace:GetServerTimeNow(), 4)
end

local function cameraDistance(position)
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - position).Magnitude else 0
end

--- 19.12.2026 (Wunsch des Nutzers): stehende Krater, damit ein Krater beim Einsammeln der Beute sofort verschwinden kann.
local standing = {}

--- Teile bis endsAt stehen lassen, dann ausblenden und löschen. `onFade` läuft beim Ausblenden (Emitter aus).
local function fadeAt(parts, endsAt, onFade, fadeSeconds)
	local fade = fadeSeconds or S.craterFadeSeconds
	task.delay(seconds(endsAt), function()
		if onFade then
			onFade()
		end
		for _, p in parts do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(fade), { Transparency = 1 }):Play()
				Debris:AddItem(p, if onFade then fade + 6 else fade + 0.2) -- mit Rauch: bis die letzten Wolken weg sind
			end
		end
	end)
end

--- Lage auf einer schrägen Fläche: Y-Achse = Normale, gedreht um `yaw`.
local function alignedCFrame(position, normal, yaw)
	local up = Vector3.yAxis
	local cf = CFrame.new(position)
	local axis = up:Cross(normal)
	if axis.Magnitude > 1e-3 then
		cf *= CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(up:Dot(normal), -1, 1)))
	end
	return cf * CFrame.Angles(0, yaw, 0)
end

local function ignoreList()
	local ignore = { fxFolder() }
	local loot = Workspace:FindFirstChild("MeteorEvent")
	if loot then
		table.insert(ignore, loot)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	for _, model in CollectionService:GetTagged("DinoModel") do
		if model:IsDescendantOf(Workspace) then
			table.insert(ignore, model)
		end
	end
	return ignore
end

--- Senkrechter Strahl von topY nach unten bei (x, z). RaycastResult oder nil.
local function castDown(x, z, topY)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreList()
	params.IgnoreWater = false
	local ok, result = pcall(function()
		return Workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -1400, 0), params)
	end)
	return if ok then result else nil
end

--- Passt ein Krater auf die getroffene Fläche? Gelände oder grosse, ebene Teile; sonst (Baumkrone, Zaun) kein Krater.
--- Rückgabe (ok, passende Grösse).
local function craterFits(result, size)
	if result == nil or result.Normal.Y < 0.72 then
		return false, size
	end
	local hit = result.Instance
	if hit and hit:IsA("Terrain") then
		if result.Material == Enum.Material.Water then
			return false, size
		end
		return true, size
	end
	if hit and hit:IsA("BasePart") then
		local smallest = math.min(hit.Size.X, hit.Size.Z)
		if hit.Shape ~= Enum.PartType.Block and hit:IsA("Part") then
			smallest = math.min(hit.Size.X, hit.Size.Y, hit.Size.Z)
		end
		if smallest < 10 then
			return false, size
		end
		return true, math.min(size, smallest * 1.3)
	end
	return false, size
end

---------------------------------------------------------------------------
-- Kamera-Wackeln (eines zur Zeit; ein stärkeres ersetzt ein schwächeres)
---------------------------------------------------------------------------
local shakeState = nil
local shakeBound = false
local SHAKE_NAME = "MeteorEventShake"

local function shakeStrengthNow()
	if shakeState == nil then
		return 0
	end
	local t = os.clock() - shakeState.started
	if t >= S.shakeSeconds then
		return 0
	end
	local fade = 1 - t / S.shakeSeconds
	return shakeState.strength * fade * fade
end

local function shake(position, scale)
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	if distance >= S.shakeMax then
		return
	end
	local strength = scale or 1
	if distance > S.shakeNear then
		strength *= 1 - (distance - S.shakeNear) / (S.shakeMax - S.shakeNear)
	end
	if strength <= shakeStrengthNow() then
		return
	end
	shakeState = { started = os.clock(), strength = strength, seed = math.random() * 100 }
	if shakeBound then
		return
	end
	shakeBound = true
	RunService:BindToRenderStep(SHAKE_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		local amount = shakeStrengthNow() * S.shakeDegrees
		if amount <= 0 or cam == nil or cam.CameraType == Enum.CameraType.Scriptable then
			shakeState = nil
			shakeBound = false
			RunService:UnbindFromRenderStep(SHAKE_NAME)
			return
		end
		local t = os.clock() - shakeState.started
		local seed = shakeState.seed
		cam.CFrame = cam.CFrame * CFrame.Angles(
			math.rad(math.noise(seed, t * 24) * amount),
			math.rad(math.noise(seed + 10, t * 24) * amount),
			math.rad(math.noise(seed + 20, t * 20) * amount * 0.5)
		)
	end)
end

---------------------------------------------------------------------------
-- Krater (bleibt bis endsAt)
---------------------------------------------------------------------------
local function craterTemplate()
	local folder = ReplicatedStorage:FindFirstChild("MeteorAssets")
	local template = folder and folder:FindFirstChild("MeteorCrater")
	return if template and template:IsA("BasePart") then template else nil
end

--- Krater an `ground`. opts.size (Studs), opts.normal (Neigung), opts.fx: "full" (Flammen, Rauchsäule, Glut, rotes Licht),
--- "lite" (etwas Rauch und Glut), "none". opts.cheap: einfacher Krater statt Mesh (weit weg).
function BigMeteor.crater(ground, endsAt, opts)
	opts = opts or {}
	local folder = fxFolder()
	local size = tonumber(opts.size) or S.craterSize
	local normal = if typeof(opts.normal) == "Vector3" then opts.normal else Vector3.yAxis
	local cf = alignedCFrame(ground, normal, math.random() * math.pi * 2)
	local parts = {}
	local function add(p)
		p.Parent = folder
		table.insert(parts, p)
		return p
	end

	local template = if opts.cheap then nil else craterTemplate()
	if template then
		local k = size / S.meshDiameter
		local mesh = template:Clone()
		mesh.Size = template.Size * k
		-- kleiner Zufalls-Versatz: überlappende Krater flimmern nicht
		mesh.CFrame = cf * CFrame.new(0, mesh.Size.Y / 2 - S.meshBottom * k + math.random() * 0.05, 0)
		add(mesh)
	else
		add(discAt("CraterScorch", cf * CFrame.new(0, 0.1 + math.random() * 0.05, 0), size * 1.1, 0.3, Color3.fromRGB(26, 20, 18), Enum.Material.Basalt))
		add(discAt("CraterGlow", cf * CFrame.new(0, 0.2, 0), size * 0.45, 0.3, Color3.fromRGB(200, 70, 25), Enum.Material.Neon, 0.55))
	end

	local fx = opts.fx or "none"
	if fx == "none" then
		fadeAt(parts, endsAt, nil, opts.fade)
		table.insert(standing, { ground = ground, parts = parts })
		return parts
	end
	local holder = add(part({ Name = "CraterFx", Size = Vector3.new(size * 0.4, 1, size * 0.4), CFrame = cf * CFrame.new(0, 1.5, 0), Transparency = 1 }))
	local full = fx == "full"
	local flames = if full then emitter(holder, {
		Texture = TEX.fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 70), Color3.fromRGB(230, 50, 15)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.16), NumberSequenceKeypoint.new(1, 1) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.7, 1.4),
		Rate = 10,
		Speed = NumberRange.new(5, 12),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(15, 15),
		LightEmission = 0.45,
	}) else nil
	local smoke = emitter(holder, {
		Texture = TEX.smoke,
		Color = ColorSequence.new(Color3.fromRGB(46, 38, 34), Color3.fromRGB(20, 17, 16)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.18), NumberSequenceKeypoint.new(1, size * 0.7) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(4, 7),
		Rate = if full then 7 else 2,
		Speed = NumberRange.new(7, 12),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(12, 12),
		Acceleration = Vector3.new(3, 4, 0),
		RotSpeed = NumberRange.new(-20, 20),
	})
	local embers = emitter(holder, {
		Texture = TEX.sparkles,
		Color = GOLD, -- 16.12.2026: feine Goldfunken
		Size = goldSize(0.35),
		Transparency = GOLD_FADE,
		RotSpeed = NumberRange.new(-60, 60),
		Lifetime = NumberRange.new(1.5, 3),
		Rate = if full then 14 else 4,
		Speed = NumberRange.new(8, 22),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, 6, 0),
		LightEmission = 0.5,
	})
	if flames then
		flames.Enabled = true
	end
	smoke.Enabled, embers.Enabled = true, true
	local light, pulse = nil, nil
	if full then
		light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 100, 40)
		-- 15.12.2026: Licht gedämpft (Wunsch des Nutzers: in der Lobby viel zu grell)
		light.Range = math.clamp(size * 1.6, 24, 55)
		light.Brightness = 1
		light.Shadows = false
		light.Parent = holder
		pulse = RunService.Heartbeat:Connect(function()
			if light.Parent then
				light.Brightness = 1 + math.noise(os.clock() * 6, size) * 0.35
			end
		end)
	end
	local function quench()
		if pulse then
			pulse:Disconnect()
		end
		if flames then
			flames.Enabled = false
		end
		smoke.Enabled, embers.Enabled = false, false
		if light then
			TweenService:Create(light, TweenInfo.new(S.craterFadeSeconds), { Brightness = 0 }):Play()
		end
	end
	fadeAt(parts, endsAt, quench)
	table.insert(standing, { ground = ground, parts = parts, quench = quench })
	return parts
end

---------------------------------------------------------------------------
-- Einschlag
---------------------------------------------------------------------------
local function ring(ground, color, finalSize, seconds, startTransparency, delay)
	task.delay(delay or 0, function()
		local r = disc("Shockwave", ground + Vector3.new(0, 0.6, 0), 4, 0.8, color, Enum.Material.Neon, startTransparency)
		r.Parent = fxFolder()
		TweenService:Create(r, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.8, finalSize, finalSize),
			Transparency = 1,
		}):Play()
		Debris:AddItem(r, seconds + 0.2)
	end)
end

--- So lange bleiben die Brocken eines Einschlags liegen (Sekunden), dann blenden sie in 1 s aus.
local DEBRIS_SECONDS = 3.5

local function debris(ground, endsAt, count)
	local folder = fxFolder()
	local parts = {}
	for i = 1, count do
		local s = 1.5 + math.random() * 4
		local rock = part({
			Name = "MeteorDebris",
			Size = Vector3.new(s, s * (0.6 + math.random() * 0.6), s * (0.7 + math.random() * 0.5)),
			CFrame = CFrame.new(ground + Vector3.new(0, 4, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Color = if i % 4 == 0 then Color3.fromRGB(150, 55, 20) else Color3.fromRGB(44, 34, 30),
			Material = if i % 4 == 0 then Enum.Material.CrackedLava else Enum.Material.Basalt,
		})
		rock.Parent = folder
		table.insert(parts, rock)
		local a = math.random() * math.pi * 2
		local horizontal = 25 + math.random() * 60
		local velocity = Vector3.new(math.cos(a) * horizontal, 60 + math.random() * 60, math.sin(a) * horizontal)
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 8
		local position = rock.Position
		local floorY = ground.Y + s * 0.3
		local connection
		connection = RunService.Heartbeat:Connect(function(dt)
			velocity += Vector3.new(0, -140 * dt, 0)
			position += velocity * dt
			if position.Y <= floorY then
				position = Vector3.new(position.X, floorY, position.Z)
				connection:Disconnect()
			end
			if rock.Parent == nil then
				connection:Disconnect()
				return
			end
			rock.CFrame = CFrame.new(position) * (rock.CFrame - rock.Position) * CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
		end)
	end
	-- 15.12.2026 (Wunsch des Nutzers): die herumfliegenden Brocken verschwinden schnell wieder (nicht erst bei endsAt)
	task.delay(DEBRIS_SECONDS, function()
		for _, p in parts do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(1), { Transparency = 1 }):Play()
				Debris:AddItem(p, 1.2)
			end
		end
	end)
end

--- Einschlag. opts.tier: "full" (Beute-Meteor), "near" oder "far" (Deko); opts.size, opts.normal, opts.crater (false = kein
--- Krater), opts.cheap (einfacher Krater), opts.craterFx ("full"|"lite"|"none").
function BigMeteor.impact(ground, endsAt, quiet, opts)
	opts = opts or {}
	local tier = opts.tier or "full"
	local folder = fxFolder()
	local distance = cameraDistance(ground)
	local size = tonumber(opts.size) or S.craterSize
	local scale = size / S.craterSize

	local holder = part({ Name = "ImpactFx", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(ground + Vector3.new(0, 3, 0)), Transparency = 1 })
	holder.Parent = folder
	Debris:AddItem(holder, 9)

	if tier ~= "far" or distance < S.soundDistance then
		local explosion = Instance.new("Explosion")
		explosion.Position = ground
		explosion.BlastRadius = if tier == "far" then 30 * scale else 60 * scale
		explosion.BlastPressure = 0
		explosion.DestroyJointRadiusPercent = 0
		explosion.ExplosionType = Enum.ExplosionType.NoCraters
		explosion.Parent = folder
	end
	if distance < S.soundDistance and mayImpactSound(tier) then
		local volume = if tier == "full" then 1 else 0.6
		-- 22.12.2026 (Wunsch des Nutzers: "kein wirklicher Einschlag"): weit hörbar, vorher war der Knall nach wenigen Studs weg
		local reach = if tier == "full" then 160 else 90
		-- etwas tiefer und damit länger; das Ausklingen macht der Nachhall (Config/Sounds, reverb)
		playSound("meteorImpact", holder, volume * 1.8, 0.86 + math.random() * 0.08, reach)
	end

	if tier == "full" then
		ring(ground, Color3.fromRGB(230, 130, 50), 300 * scale, 1.3, 0.45, 0)
		ring(ground, Color3.fromRGB(255, 220, 180), 200 * scale, 0.8, 0.6, 0.05)
		ring(ground, Color3.fromRGB(220, 60, 25), 140 * scale, 1.7, 0.6, 0.25)
	elseif tier == "near" then
		ring(ground, Color3.fromRGB(230, 120, 45), 160 * scale, 1.1, 0.55, 0)
	end

	local counts = if tier == "full" then { 110, 80, 130 } elseif tier == "near" then { 45, 35, 50 } else { 16, 14, 0 }
	local dust = emitter(holder, {
		Texture = TEX.smoke,
		Color = ColorSequence.new(Color3.fromRGB(150, 110, 80), Color3.fromRGB(60, 50, 46)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 9 * scale), NumberSequenceKeypoint.new(1, 38 * scale) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(2.5, 5),
		Speed = NumberRange.new(35, 85),
		SpreadAngle = Vector2.new(85, 85),
		Drag = 2,
		Acceleration = Vector3.new(0, 5, 0),
		RotSpeed = NumberRange.new(-40, 40),
		Rotation = NumberRange.new(0, 360),
	})
	local fire = emitter(holder, {
		Texture = TEX.fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 60, 15)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14 * scale), NumberSequenceKeypoint.new(1, 3) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.7, 1.4),
		Speed = NumberRange.new(35, 90),
		SpreadAngle = Vector2.new(75, 75),
		LightEmission = 0.5,
		Drag = 3,
	})
	dust:Emit(counts[1])
	fire:Emit(counts[2])
	if counts[3] > 0 then
		local sparks = emitter(holder, {
			Texture = TEX.sparkles,
			Color = GOLD, -- 16.12.2026: feine Goldfunken statt grosser Sterne
			Size = goldSize(0.6),
			Transparency = GOLD_FADE,
			Drag = 1,
			Lifetime = NumberRange.new(1, 2.2),
			Speed = NumberRange.new(70, 140),
			SpreadAngle = Vector2.new(65, 65),
			Acceleration = Vector3.new(0, -70, 0),
			LightEmission = 0.6,
		})
		sparks:Emit(counts[3])
	end
	if tier ~= "far" then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 70)
		light.Range = if tier == "full" then 110 else 60
		light.Brightness = if tier == "full" then 6 else 3
		light.Shadows = false
		light.Parent = holder
		TweenService:Create(light, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	end

	if tier == "full" then
		debris(ground, endsAt, 16)
	elseif tier == "near" and distance < S.debrisDistance then
		debris(ground, endsAt, 6)
	end
	if opts.crater ~= false then
		BigMeteor.crater(ground, endsAt, {
			size = size,
			normal = opts.normal,
			cheap = opts.cheap,
			fade = opts.craterFade,
			fx = opts.craterFx or (if tier == "full" then "full" else "none"),
		})
	end

	if not quiet then
		if tier == "full" then
			shake(ground, 1)
			if distance < S.flashDistance then
				Meteor.flash()
			end
		elseif tier == "near" then
			shake(ground, 0.4)
		end
	end
end

---------------------------------------------------------------------------
-- Anflug
---------------------------------------------------------------------------
--- Meteor-Brocken (15.12.2026, Wunsch des Nutzers: "mehr High Quality"): klumpiger Gesteinsbrocken aus einem Kern und
--- mehreren runden Buckeln (CrackedLava, dunkel bis glühend) statt einer glatten Kugel. Das Glühen
--- kommt aus einem Partikel-Mantel in fly(). Rückgabe: Hauptteil und Liste { part, offset } für die Bewegung.
local function buildRock(size, lite)
	local core = part({
		Name = "BigMeteor",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		Color = Color3.fromRGB(170, 60, 22),
		Material = Enum.Material.CrackedLava,
	})
	local pieces = { { part = core, offset = CFrame.identity } }
	-- 15.12.2026 (Wunsch des Nutzers: Meteore sollen ein wenig leuchten): weicher Glut-Schein knapp um den Brocken
	-- 16.12.2026 (Wunsch des Nutzers: richtig leuchten): Schein heller (Config glow), dazu ein weicher Hof aussen herum
	local shine = part({
		Name = "Shine",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size * 1.12, size * 1.12, size * 1.12),
		Color = Color3.fromRGB(255, 140, 60),
		Material = Enum.Material.Neon,
		Transparency = glow("shineTransparency", 0.5),
	})
	shine.Parent = core
	table.insert(pieces, { part = shine, offset = CFrame.identity })
	local halo = part({
		Name = "Halo",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size * 1.75, size * 1.75, size * 1.75),
		Color = Color3.fromRGB(255, 120, 40),
		Material = Enum.Material.Neon,
		Transparency = glow("haloTransparency", 0.8),
	})
	halo.Parent = core
	table.insert(pieces, { part = halo, offset = CFrame.identity })
	local count = if lite then 6 else 14
	local golden = math.pi * (3 - math.sqrt(5))
	for i = 1, count do
		-- gleichmässig auf der Kugel verteilt (Fibonacci), leicht verwackelt
		local y = 1 - (i - 0.5) / count * 2
		local r = math.sqrt(1 - y * y)
		local theta = golden * i + math.random() * 0.6
		local dir = Vector3.new(math.cos(theta) * r, y, math.sin(theta) * r)
		local s = size * (0.3 + math.random() * 0.22)
		local lava = i % 3 == 0
		local bump = part({
			Name = "Lump",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(s, s, s),
			-- alle mit Lava-Struktur (Basalt/Slate wirken hier glatt); dunkle Buckel zeigen die Risse kaum
			Color = if lava then Color3.fromRGB(175, 62, 22) elseif i % 2 == 0 then Color3.fromRGB(60, 36, 26) else Color3.fromRGB(82, 48, 30),
			Material = Enum.Material.CrackedLava,
		})
		local offset = CFrame.new(dir * size * (0.33 + math.random() * 0.06)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		bump.Parent = core
		table.insert(pieces, { part = bump, offset = offset })
	end
	return core, pieces
end

--- Meteor mit Flammenschweif. extra.offset = Startpunkt relativ zum Ziel; extra.lite = ohne Licht, weniger Teile (Deko).
local function fly(target, size, flightSeconds, startAlpha, onArrive, extra)
	local folder = fxFolder()
	local lite = extra and extra.lite
	local startPos = target + (extra and extra.offset or S.startOffset)
	local direction = (target - startPos).Unit
	local rock, pieces = buildRock(size, lite)
	-- kleines Licht auch an Deko-Meteoren (schwach), damit sie am dunklen Himmel leuchten
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 130, 50)
	-- 16.12.2026 (Wunsch des Nutzers): heller und weiter (Config glow)
	light.Range = math.min(size * glow("lightRange", 5) * (if lite then 0.8 else 1), 60)
	light.Brightness = glow("lightBrightness", 4) * (if lite then 0.65 else 1)
	light.Shadows = false
	light.Parent = rock
	-- Schweif: glatte Leuchtspur (Trail) hinter dem Brocken plus Feuer und Rauch als Partikel
	local back = Instance.new("Attachment")
	back.Parent = rock
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, size * glow("trailWidth", 0.6), 0) -- 16.12.2026: breitere Leuchtspur
	top.Parent = rock
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -size * glow("trailWidth", 0.6), 0)
	bottom.Parent = rock
	local streak = Instance.new("Trail")
	streak.Attachment0 = top
	streak.Attachment1 = bottom
	streak.FaceCamera = true
	-- 16.12.2026 (Wunsch des Nutzers): heller, längerer Schweif
	streak.Lifetime = if lite then 0.5 else 0.7
	streak.LightEmission = 1
	streak.LightInfluence = 0
	streak.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 190)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 130, 45)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 30, 15)),
	})
	streak.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	streak.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
	streak.Parent = rock
	local trail = emitter(back, {
		Texture = TEX.fire,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 205, 110)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 110, 35)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 35, 15)),
		}),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.8), NumberSequenceKeypoint.new(0.5, size * 0.55), NumberSequenceKeypoint.new(1, 1.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Rate = if lite then 40 else 80,
		Speed = NumberRange.new(2, 8),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		LightEmission = 0.55,
	})
	local smoke = emitter(back, {
		Texture = TEX.smoke,
		Color = ColorSequence.new(Color3.fromRGB(58, 48, 44), Color3.fromRGB(30, 26, 25)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(1, size * 2.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.8, 3.2),
		Rate = if lite then 10 else 30,
		Speed = NumberRange.new(1, 4),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
	})
	-- 16.12.2026 (Wunsch des Nutzers): feine Goldfunken, die hinter dem Meteor ausglühen und leicht absinken
	-- (jetzt auch an Deko-Meteoren, dort weniger)
	local sparks = emitter(back, {
		Texture = TEX.sparkles,
		Color = GOLD,
		Size = goldSize(0.35),
		Transparency = GOLD_FADE,
		Lifetime = NumberRange.new(0.8, 1.6),
		Rate = if lite then 22 else 45,
		Speed = NumberRange.new(2, 9),
		SpreadAngle = Vector2.new(60, 60),
		Drag = 1.5,
		Acceleration = Vector3.new(0, -6, 0),
		RotSpeed = NumberRange.new(-60, 60),
		LightEmission = 1,
	})
	-- glühender Mantel direkt um den Brocken (flackert, Hitze beim Eintritt in die Luft)
	local core = Instance.new("Attachment")
	core.Parent = rock
	local mantle = emitter(core, {
		Texture = TEX.fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 170, 80), Color3.fromRGB(220, 70, 25)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.75), NumberSequenceKeypoint.new(1, size * 0.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.18, 0.3),
		Rate = if lite then 25 else 45,
		Speed = NumberRange.new(0, 2),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
		LightEmission = 1, -- 16.12.2026: heller
		LockedToPart = true,
	})
	mantle.Enabled = true
	trail.Enabled, smoke.Enabled = true, true
	if sparks then
		sparks.Enabled = true
	end
	local function place(cf)
		for _, piece in pieces do
			piece.part.CFrame = cf * piece.offset
		end
	end
	place(CFrame.lookAt(startPos, target))
	rock.Parent = folder

	local started = os.clock()
	local spinA, spinB = 1.6 + math.random(), 1.1 + math.random()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / flightSeconds
		local alpha = math.clamp(startAlpha + (1 - startAlpha) * t, 0, 1)
		local eased = alpha ^ 1.8
		local position = startPos + (target - startPos) * eased
		local now = os.clock()
		local cf = CFrame.new(position, position + direction) * CFrame.Angles(now * spinA, now * spinB, 0)
		place(cf)
		back.WorldPosition = position - direction * size * 0.45
		if t >= 1 or rock.Parent == nil then
			connection:Disconnect()
			trail.Enabled, smoke.Enabled = false, false
			mantle.Enabled = false
			streak.Enabled = false
			if sparks then
				sparks.Enabled = false
			end
			if light then
				light.Enabled = false
			end
			for _, piece in pieces do
				piece.part.Transparency = 1
			end
			Debris:AddItem(rock, 4)
			onArrive()
		end
	end)
	return rock
end

---------------------------------------------------------------------------
-- Leuchtender Einfach-Meteor (16.12.2026, Wunsch des Nutzers: Meteore leuchten, mehr Meteore, Handy flüssig)
---------------------------------------------------------------------------
--- Für ferne Deko- und Umgebungs-Meteore: Neon-Kern mit weichem Hof, Licht, Leuchtspur und etwas Feuer. Die Teile werden
--- nach dem Einschlag versteckt und wiederverwendet (Pool), statt jedes Mal neu gebaut und gelöscht zu werden.
local SIMPLE_POOL_MAX = 24
local simplePool = {}

local function newSimple()
	local core = part({
		Name = "GlowMeteor",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		Color = Color3.fromRGB(255, 196, 120),
		Material = Enum.Material.Neon,
	})
	local halo = part({
		Name = "Halo",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		Color = Color3.fromRGB(255, 110, 40),
		Material = Enum.Material.Neon,
	})
	halo.Parent = core
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Shadows = false
	light.Parent = core
	local top = Instance.new("Attachment")
	top.Parent = core
	local bottom = Instance.new("Attachment")
	bottom.Parent = core
	local back = Instance.new("Attachment")
	back.Parent = core
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.Lifetime = 0.8
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Enabled = false
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 190)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 130, 45)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 30, 15)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
	trail.Parent = core
	local fire = emitter(back, {
		Texture = TEX.fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 205, 110), Color3.fromRGB(200, 50, 20)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.35, 0.6),
		Rate = 22,
		Speed = NumberRange.new(1, 4),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		LightEmission = 1,
	})
	-- 16.12.2026: feine Goldfunken auch am fernen Meteor
	local dust = emitter(back, {
		Texture = TEX.sparkles,
		Color = GOLD,
		Size = goldSize(0.5),
		Transparency = GOLD_FADE,
		Lifetime = NumberRange.new(0.8, 1.5),
		Rate = 18,
		Speed = NumberRange.new(2, 8),
		SpreadAngle = Vector2.new(60, 60),
		Drag = 1.5,
		Acceleration = Vector3.new(0, -6, 0),
		LightEmission = 1,
	})
	return { core = core, halo = halo, light = light, top = top, bottom = bottom, back = back, trail = trail, fire = fire, dust = dust }
end

local function takeSimple(size)
	local m = table.remove(simplePool)
	if m == nil or m.core.Parent == nil then
		m = newSimple()
	end
	local width = glow("trailWidth", 0.6)
	-- fern: Kern und Hof gross genug, dass man sie gut sieht
	m.core.Size = Vector3.one * size
	m.halo.Size = Vector3.one * size * 2.3
	m.core.Transparency = 0
	m.halo.Transparency = glow("haloTransparency", 0.8)
	m.top.Position = Vector3.new(0, size * width * 1.4, 0)
	m.bottom.Position = Vector3.new(0, -size * width * 1.4, 0)
	m.fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 1.1), NumberSequenceKeypoint.new(1, 1) })
	m.light.Range = math.min(size * glow("lightRange", 5) * 0.8, 60)
	m.light.Brightness = glow("lightBrightness", 4) * 0.65
	m.light.Enabled = true
	return m
end

local function releaseSimple(m)
	m.trail.Enabled = false
	m.fire.Enabled = false
	m.dust.Enabled = false
	m.light.Enabled = false
	m.core.Transparency = 1
	m.halo.Transparency = 1
	-- Spur und Funken auslaufen lassen, dann zurück in den Pool
	task.delay(1.2, function()
		if m.core.Parent ~= nil and #simplePool < SIMPLE_POOL_MAX then
			table.insert(simplePool, m)
		else
			m.core:Destroy()
		end
	end)
end

local function flySimple(target, size, flightSeconds, startAlpha, onArrive, offset)
	local m = takeSimple(size)
	local startPos = target + (offset or S.startOffset)
	local direction = (target - startPos).Unit
	local function place(position)
		local cf = CFrame.lookAt(position, position + direction)
		m.core.CFrame = cf
		m.halo.CFrame = cf
	end
	place(startPos + (target - startPos) * math.clamp(startAlpha, 0, 1) ^ 1.8)
	m.core.Parent = fxFolder()
	m.trail:Clear()
	m.trail.Enabled = true
	m.fire.Enabled = true
	m.dust.Enabled = true
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / flightSeconds
		local alpha = math.clamp(startAlpha + (1 - startAlpha) * t, 0, 1)
		local position = startPos + (target - startPos) * alpha ^ 1.8
		place(position)
		m.back.WorldPosition = position - direction * size * 0.4
		if t >= 1 or m.core.Parent == nil then
			connection:Disconnect()
			releaseSimple(m)
			onArrive()
		end
	end)
end

--- Beute-Meteor (Server-Einschlag mit Beute im Krater).
function BigMeteor.run(spec)
	local target = spec.position
	local ground = Meteor.findGround(target)
	local size = tonumber(spec.craterSize) or S.craterSize
	local fallSeconds = math.max(tonumber(spec.fallSeconds) or 3, 0.1)
	local impactIn = math.clamp(tonumber(spec.impactIn) or fallSeconds, 0, fallSeconds)
	local function quiet()
		if type(spec.quiet) == "function" then
			local ok, result = pcall(spec.quiet)
			return ok and result == true
		end
		return spec.quiet == true
	end
	local function arrive(warning)
		if warning then
			warning:Destroy()
		end
		local ok, err = pcall(BigMeteor.impact, ground, spec.endsAt, quiet(), { tier = "full", size = size })
		if not ok then
			warn(`[MeteorEvent] Einschlag-Effekt: {err}`)
		end
		if type(spec.onImpact) == "function" then
			task.spawn(spec.onImpact, ground)
		end
	end
	if impactIn <= 0.05 then
		arrive(nil)
		return
	end

	-- Warnring am Boden: pulsiert rot, bis der Meteor einschlägt
	local warning = disc("MeteorWarning", ground + Vector3.new(0, 0.5, 0), size * 1.3, 0.4, Color3.fromRGB(220, 40, 20), Enum.Material.Neon, 0.75)
	warning.Parent = fxFolder()
	local pulse = RunService.Heartbeat:Connect(function()
		if warning.Parent then
			warning.Transparency = 0.72 + 0.15 * math.sin(os.clock() * 9)
		end
	end)
	local rock = fly(target, S.rockSize, impactIn, 1 - impactIn / fallSeconds, function()
		pulse:Disconnect()
		arrive(warning)
	end)
	-- 22.12.2026 (Wunsch des Nutzers): das Pfeifen kommt in den letzten zwei Sekunden und endet mit dem Einschlag
	if cameraDistance(ground) < 450 then
		task.delay(math.max(impactIn - 2, 0), function()
			if rock and rock.Parent and os.clock() - lastWhistle >= SOUND_GAP.whistle then
				lastWhistle = os.clock()
				playSound("meteorFall", rock, 0.6, 1 + math.random() * 0.12, 40)
			end
		end)
	end
end

--- 16.12.2026: so viele Deko-Meteore sind gerade in der Luft (Grenze Config decor.maxActive, Handy maxActiveTouch).
local activeDecor = 0

local function isTouch()
	local ok, result = pcall(function()
		return UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end)
	if ok then
		return result == true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function decorCap()
	local decor = if type(Cfg.decor) == "table" then Cfg.decor else {}
	local cap = if isTouch() then decor.maxActiveTouch else decor.maxActive
	return tonumber(cap) or 40
end

--- Deko-Meteor ohne Beute (ausserhalb, neben Lobby und Arena, Lobby-Rand, Arena; seit 16.12.2026 auch die Umgebungs-
--- Meteore ausserhalb des Events, spec.ambient: ohne Krater-Feuer). Ort (x, z) in Welt-Koordinaten, Boden per Strahl ab topY.
function BigMeteor.decor(spec)
	if activeDecor >= decorCap() then
		return
	end
	local result = castDown(spec.x, spec.z, spec.topY)
	if result == nil then
		return
	end
	local ground = result.Position
	local distance = cameraDistance(ground)
	local fallSeconds = math.max(tonumber(spec.fallSeconds) or 3, 0.1)
	local impactIn = math.clamp(tonumber(spec.impactIn) or fallSeconds, 0, fallSeconds)
	local fits, size = craterFits(result, tonumber(spec.size) or S.craterSize)
	local tier = if distance < S.nearDistance then "near" else "far"
	local opts = {
		tier = tier,
		size = size,
		normal = result.Normal,
		crater = fits,
		cheap = distance > S.meshDistance,
		-- 22.12.2026 (Wunsch des Nutzers): Krater ohne Beute verschwinden direkt wieder, darum ohne Rauch und Glut
		craterFx = "none",
		craterFade = 0.8,
	}
	activeDecor += 1
	local function arrive()
		activeDecor = math.max(activeDecor - 1, 0)
		local ok, err = pcall(BigMeteor.impact, ground, spec.endsAt, spec.quiet == true, opts)
		if not ok then
			warn(`[MeteorEvent] Deko-Einschlag: {err}`)
		end
	end
	if impactIn <= 0.05 then
		arrive()
		return
	end
	local rock = tonumber(spec.rock) or 12
	local startAlpha = 1 - impactIn / fallSeconds
	-- 16.12.2026: ferne Meteore als leuchtender Einfach-Meteor (Teile aus dem Pool), nahe als Gesteinsbrocken mit Glut
	if distance > glow("simpleDistance", 380) then
		flySimple(ground, rock, impactIn, startAlpha, arrive, spec.offset)
	else
		fly(ground, rock, impactIn, startAlpha, arrive, { offset = spec.offset, lite = true })
	end
end

--- Sternschnuppe: kleiner Meteor in der Ferne, am Ziel nur ein Feuerball (kein Krater, kein Wackeln).
function BigMeteor.streak(target)
	local ground = Meteor.findGround(target)
	local side = if math.random() < 0.5 then -1 else 1
	fly(ground, 9, 2.4 + math.random() * 0.8, 0, function()
		local holder = part({ Name = "StreakFx", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(ground + Vector3.new(0, 2, 0)), Transparency = 1 })
		holder.Parent = fxFolder()
		local fire = emitter(holder, {
			Texture = TEX.fire,
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(240, 60, 20)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 2) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(20, 50),
			SpreadAngle = Vector2.new(70, 70),
			LightEmission = 1,
		})
		local smoke = emitter(holder, {
			Texture = TEX.smoke,
			Color = ColorSequence.new(Color3.fromRGB(70, 55, 48)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 26) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(2, 4),
			Speed = NumberRange.new(10, 30),
			SpreadAngle = Vector2.new(80, 80),
		})
		fire:Emit(40)
		smoke:Emit(26)
		Debris:AddItem(holder, 6)
	end, { offset = Vector3.new(side * 200, 420, -140) })
end

--- Lichtblitz, wenn jemand die Beute geholt hat.
--- Krater an `position` sofort ausblenden (Beute eingesammelt). Liegen dort zwei, verschwindet einer.
local function removeCrater(position)
	local best, bestDistance = nil, 4
	for index = #standing, 1, -1 do
		local entry = standing[index]
		local first = entry.parts[1]
		if first == nil or first.Parent == nil then
			table.remove(standing, index)
		else
			local dx, dz = entry.ground.X - position.X, entry.ground.Z - position.Z
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < bestDistance then
				best, bestDistance = entry, distance
			end
		end
	end
	if best == nil then
		return
	end
	table.remove(standing, table.find(standing, best))
	if best.quench then
		best.quench()
	end
	for _, p in best.parts do
		TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		Debris:AddItem(p, 0.8)
	end
end

function BigMeteor.pickup(position)
	removeCrater(position)
	local holder = part({ Name = "PickupFx", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(position + Vector3.new(0, 4, 0)), Transparency = 1 })
	holder.Parent = fxFolder()
	local sparks = emitter(holder, {
		Texture = TEX.sparkles,
		Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), Color3.fromRGB(255, 190, 60)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.7, 1.4),
		Speed = NumberRange.new(15, 40),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 1,
	})
	sparks:Emit(70)
	ring(position - Vector3.new(0, 0.2, 0), Color3.fromRGB(255, 225, 120), 44, 0.6, 0.2, 0)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 225, 140)
	light.Range = 30
	light.Brightness = 3
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(0.8), { Brightness = 0 }):Play()
	Debris:AddItem(holder, 3)
end

return BigMeteor
