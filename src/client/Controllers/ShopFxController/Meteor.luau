--!nonstrict
--[[
	ShopFxController/Meteor.luau – Meteor im Anflug, Einschlag, Kamera-Wackeln, Bildschirm-Blitz (Shop-Ausbau 08.12.2026).

	Nur Optik auf diesem Client (alles in workspace.ShopFxClient, lokal). Der Server entscheidet Zeit und Ort.

	    Meteor.run({
	        position = Vector3,        -- Einschlagpunkt (Server: impactPosition)
	        impactIn = Sekunden,       -- bis zum Einschlag (Server-Zeit impactAt - jetzt)
	        fallSeconds = Sekunden,    -- ganze Flugzeit (Server: fallSeconds); später Beitritt = Meteor startet weiter unten
	        endsAt = Server-Zeit,      -- so lange bleibt der Krater (rauchend)
	        quiet = function() -> boolean,   -- true: kein Kamera-Wackeln, kein Blitz (Kampf, ui.quietInBattle)
	        onImpact = function(position),
	    })
	    Meteor.crater(position, endsAt)     -- nur Krater (später Beitritt nach dem Einschlag)
	    Meteor.init({ displayOrder = 41 })  -- ScreenGui für den Blitz (Config/Monetization ui.meteorDisplayOrder)

	Partikel nutzen die eingebauten Roblox-Texturen (rbxasset://textures/particles/...), keine Assets nötig.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Meteor = {}

--- Offene Werte (Standard, leicht änderbar). Grössen in Studs.
-- STUDIO-TEST: alle Grössen, Farben, Partikelmengen und die Kamera-Stärke im Spiel prüfen (PC und Handy).
Meteor.Settings = {
	--- Startpunkt relativ zum Einschlag (schräg von oben).
	startOffset = Vector3.new(-150, 320, 110),
	size = 12,
	color = Color3.fromRGB(70, 52, 44),
	material = Enum.Material.Basalt,
	glowColor = Color3.fromRGB(255, 140, 40),
	--- Einschlag
	explosionRadius = 40,
	shockwaveSize = 190,
	shockwaveSeconds = 1.1,
	shockwaveColor = Color3.fromRGB(255, 170, 70),
	lightRange = 90,
	lightBrightness = 12,
	lightSeconds = 1.8,
	dustCount = 70,
	fireCount = 50,
	sparkCount = 60,
	craterSize = 34,
	craterColor = Color3.fromRGB(40, 34, 30),
	lavaColor = Color3.fromRGB(255, 110, 30),
	craterFadeSeconds = 3,
	--- Boden suchen (Raycast nach unten ab Einschlagpunkt + groundRayUp).
	groundRayUp = 60,
	groundRayDown = 200,
	--- Kamera-Wackeln (Grad), stark bis nearDistance, keins mehr ab maxDistance.
	shakeSeconds = 1.4,
	shakeDegrees = 2.4,
	shakeNearDistance = 80,
	shakeMaxDistance = 450,
	--- Bildschirm-Blitz
	flashColor = Color3.fromRGB(255, 240, 210),
	flashStartTransparency = 0.05,
	flashSeconds = 0.9,
	dustColor = Color3.fromRGB(140, 100, 60),
	dustStartTransparency = 0.55,
	dustSeconds = 2.6,
	--- Ersatz, falls Config/Monetization.ui fehlt.
	displayOrder = 41,
}

local S = Meteor.Settings
local localPlayer = Players.LocalPlayer

local TEXTURES = {
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	sparkles = "rbxasset://textures/particles/sparkles_main.dds",
}

local options: { [string]: any } = {}
local flashGui: ScreenGui? = nil

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local function fxFolder(): Folder
	local existing = Workspace:FindFirstChild("ShopFxClient")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ShopFxClient"
	folder.Parent = Workspace
	return folder
end

local function anchoredPart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape -- zuerst die Form, dann die Grösse (Kugel erzwingt gleiche Kanten)
	end
	for key, value in props do
		if key ~= "Shape" then
			(part :: any)[key] = value
		end
	end
	return part
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

--- Boden unter dem Einschlagpunkt (Raycast, ohne Spieler und eigene Effekte). Kein Treffer: Punkt wie geliefert.
-- STUDIO-TEST: trifft der Raycast das Lobby-Gelände (nicht Dächer/Deko)? Sonst groundRayUp kleiner.
function Meteor.findGround(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { fxFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	-- Dinos (Begleiter, Park) nicht als Boden nehmen, sonst liegt der Krater auf einem Dino
	for _, model in CollectionService:GetTagged("DinoModel") do
		if model:IsDescendantOf(Workspace) then
			table.insert(ignore, model)
		end
	end
	params.FilterDescendantsInstances = ignore
	local origin = position + Vector3.new(0, S.groundRayUp, 0)
	local ok, result = pcall(function()
		return Workspace:Raycast(origin, Vector3.new(0, -(S.groundRayUp + S.groundRayDown), 0), params)
	end)
	if ok and result then
		return result.Position
	end
	return position
end

---------------------------------------------------------------------------
-- Bildschirm-Blitz und Kamera
---------------------------------------------------------------------------
local function ensureFlashGui(): ScreenGui
	if flashGui ~= nil and flashGui.Parent ~= nil then
		return flashGui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeteorFx"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- DisplayOrder-Regel (docs/SCHNITTSTELLEN.md): knapp über dem Banner-Band-Anfang (40)
	gui.DisplayOrder = tonumber(options.displayOrder) or S.displayOrder
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	flashGui = gui
	return gui
end

--- Kurzer Blitz, danach Staubschleier. Nichts davon fängt Eingaben ab (Active = false).
function Meteor.flash()
	local gui = ensureFlashGui()
	local function overlay(color: Color3, start: number, seconds: number)
		local frame = Instance.new("Frame")
		frame.Name = "Flash"
		frame.Size = UDim2.fromScale(1, 1)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = color
		frame.BackgroundTransparency = start
		frame.Active = false
		frame.Selectable = false
		frame.Parent = gui
		TweenService:Create(frame, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
		Debris:AddItem(frame, seconds + 0.2)
	end
	overlay(S.dustColor, S.dustStartTransparency, S.dustSeconds)
	overlay(S.flashColor, S.flashStartTransparency, S.flashSeconds)
end

local shakeId = 0
--- Kamera-Wackeln (abklingend), schwächer mit Abstand zum Einschlag.
-- STUDIO-TEST: Wirkt das Wackeln mit der Standard-Kamera (PC, Handy, Gamepad)? Bei Scriptable-Kamera (Zwischen-
-- sequenz, Kampf-Arena) wackelt nichts, damit sich der Versatz nicht aufsummiert.
function Meteor.shake(position: Vector3)
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	if distance >= S.shakeMaxDistance then
		return
	end
	local strength = 1
	if distance > S.shakeNearDistance then
		strength = 1 - (distance - S.shakeNearDistance) / (S.shakeMaxDistance - S.shakeNearDistance)
	end
	shakeId += 1
	local name = "ShopFxShake" .. shakeId
	local started = os.clock()
	local seed = math.random() * 100
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - started
		local cam = Workspace.CurrentCamera
		if t >= S.shakeSeconds or cam == nil or cam.CameraType == Enum.CameraType.Scriptable then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local fade = 1 - t / S.shakeSeconds
		local amount = S.shakeDegrees * strength * fade * fade
		local rx = math.noise(seed, t * 22) * amount
		local ry = math.noise(seed + 10, t * 22) * amount
		local rz = math.noise(seed + 20, t * 18) * amount * 0.5
		cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
	end)
end

---------------------------------------------------------------------------
-- Krater und Einschlag
---------------------------------------------------------------------------
--- Krater mit glühendem Rand und Rauch, bleibt bis endsAt (Server-Zeit), dann blendet er aus.
function Meteor.crater(position: Vector3, endsAt: number?)
	local folder = fxFolder()
	local ground = Meteor.findGround(position)
	local flat = CFrame.new(ground) * CFrame.Angles(0, 0, math.rad(90))
	local crater = anchoredPart({
		Name = "MeteorCrater",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, S.craterSize, S.craterSize),
		CFrame = flat + Vector3.new(0, 0.1, 0),
		Color = S.craterColor,
		Material = Enum.Material.Basalt,
	})
	crater.Parent = folder
	local lava = anchoredPart({
		Name = "MeteorLava",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, S.craterSize * 1.12, S.craterSize * 1.12),
		CFrame = flat + Vector3.new(0, 0.05, 0),
		Color = S.lavaColor,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
	})
	lava.Parent = folder
	local attachment = Instance.new("Attachment")
	attachment.Parent = crater
	local smoke = emitter(attachment, {
		Texture = TEXTURES.smoke,
		Color = ColorSequence.new(Color3.fromRGB(70, 64, 60)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 14) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(3, 5),
		Rate = 6,
		Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(25, 25),
		EmissionDirection = Enum.NormalId.Right, -- Zylinder liegt gedreht: +X des Teils zeigt nach oben
		LightEmission = 0,
	})
	smoke.Enabled = true

	local seconds = math.max((tonumber(endsAt) or 0) - Workspace:GetServerTimeNow(), 4)
	task.delay(seconds, function()
		smoke.Enabled = false
		for _, part in { crater, lava } do
			if part.Parent ~= nil then
				TweenService:Create(part, TweenInfo.new(S.craterFadeSeconds), { Transparency = 1 }):Play()
			end
		end
		Debris:AddItem(crater, S.craterFadeSeconds + 6)
		Debris:AddItem(lava, S.craterFadeSeconds + 0.5)
	end)
	return crater
end

--- Einschlag: Explosion (nur Optik), Schockwelle, Staub, Funken, Licht, Krater; Kamera und Blitz, falls nicht `quiet`.
function Meteor.impact(position: Vector3, endsAt: number?, quiet: boolean)
	local folder = fxFolder()
	local ground = Meteor.findGround(position)

	-- Explosion nur als Bild: kein Druck, keine zerstörten Gelenke (auch nicht die eigene Figur)
	local explosion = Instance.new("Explosion")
	explosion.Position = ground
	explosion.BlastRadius = S.explosionRadius
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
	explosion.Parent = folder

	-- Schockwelle (flacher Neon-Ring, wächst und verblasst)
	local flat = CFrame.new(ground + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local ring = anchoredPart({
		Name = "Shockwave",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 4, 4),
		CFrame = flat,
		Color = S.shockwaveColor,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
	})
	ring.Parent = folder
	TweenService:Create(ring, TweenInfo.new(S.shockwaveSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.6, S.shockwaveSize, S.shockwaveSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, S.shockwaveSeconds + 0.2)

	-- Partikel und Licht an einem unsichtbaren Teil
	local holder = anchoredPart({
		Name = "ImpactFx",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(ground + Vector3.new(0, 2, 0)),
		Transparency = 1,
	})
	holder.Parent = folder
	local attachment = Instance.new("Attachment")
	attachment.Parent = holder
	local dust = emitter(attachment, {
		Texture = TEXTURES.smoke,
		Color = ColorSequence.new(Color3.fromRGB(150, 120, 90), Color3.fromRGB(90, 80, 72)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 22) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(2, 4),
		Speed = NumberRange.new(25, 60),
		SpreadAngle = Vector2.new(80, 80),
		Drag = 2,
		Acceleration = Vector3.new(0, 4, 0),
		RotSpeed = NumberRange.new(-40, 40),
		Rotation = NumberRange.new(0, 360),
	})
	local fire = emitter(attachment, {
		Texture = TEXTURES.fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 70, 20)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(30, 70),
		SpreadAngle = Vector2.new(70, 70),
		LightEmission = 1,
		Drag = 3,
	})
	local sparks = emitter(attachment, {
		Texture = TEXTURES.sparkles,
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 120)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(60, 110),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, -60, 0),
		LightEmission = 1,
	})
	dust:Emit(S.dustCount)
	fire:Emit(S.fireCount)
	sparks:Emit(S.sparkCount)
	local light = Instance.new("PointLight")
	light.Color = S.glowColor
	light.Range = S.lightRange
	light.Brightness = S.lightBrightness
	light.Shadows = false
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(S.lightSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()
	Debris:AddItem(holder, 6)

	Meteor.crater(position, endsAt)

	if not quiet then
		Meteor.shake(ground)
		Meteor.flash()
	end
end

---------------------------------------------------------------------------
-- Anflug
---------------------------------------------------------------------------
--- Meteor fliegt bis zum Einschlag, dann Meteor.impact und spec.onImpact(position).
function Meteor.run(spec: { [string]: any })
	local target: Vector3 = spec.position
	local fallSeconds = math.max(tonumber(spec.fallSeconds) or 3, 0.1)
	local impactIn = math.clamp(tonumber(spec.impactIn) or fallSeconds, 0, fallSeconds)
	local quiet = function(): boolean
		if type(spec.quiet) == "function" then
			local ok, result = pcall(spec.quiet)
			return ok and result == true
		end
		return spec.quiet == true
	end

	local function doImpact()
		local ok, err = pcall(Meteor.impact, target, spec.endsAt, quiet())
		if not ok then
			warn(`[ShopFx] Einschlag-Effekt: {err}`)
		end
		if type(spec.onImpact) == "function" then
			task.spawn(spec.onImpact, target)
		end
	end

	if impactIn <= 0.05 then
		doImpact()
		return
	end

	local folder = fxFolder()
	local startPos = target + S.startOffset
	local direction = (target - startPos).Unit
	local rock = anchoredPart({
		Name = "Meteor",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(S.size, S.size, S.size),
		CFrame = CFrame.lookAt(startPos, target),
		Color = S.color,
		Material = S.material,
	})
	local glow = anchoredPart({
		Name = "Glow",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(S.size * 1.25, S.size * 1.25, S.size * 1.25),
		CFrame = rock.CFrame,
		Color = S.glowColor,
		Material = Enum.Material.Neon,
		Transparency = 0.55,
	})
	glow.Parent = rock
	local fire = Instance.new("Fire")
	fire.Size = S.size * 1.6
	fire.Heat = 20
	fire.Color = S.glowColor
	fire.SecondaryColor = Color3.fromRGB(255, 220, 120)
	fire.Parent = rock
	local light = Instance.new("PointLight")
	light.Color = S.glowColor
	light.Range = 50
	light.Brightness = 5
	light.Parent = rock
	local attachment = Instance.new("Attachment")
	attachment.Parent = rock
	local trail = emitter(attachment, {
		Texture = TEXTURES.fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 180, 60), Color3.fromRGB(200, 60, 20)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.size * 0.8), NumberSequenceKeypoint.new(1, 1) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Rate = 90,
		Speed = NumberRange.new(2, 6),
		LightEmission = 1,
	})
	local smoke = emitter(attachment, {
		Texture = TEXTURES.smoke,
		Color = ColorSequence.new(Color3.fromRGB(60, 56, 52)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.size * 0.6), NumberSequenceKeypoint.new(1, S.size * 1.6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.5, 2.5),
		Rate = 30,
		Speed = NumberRange.new(1, 3),
	})
	trail.Enabled = true
	smoke.Enabled = true
	rock.Parent = folder

	-- Fortschritt: späte Beitritte sehen den Meteor schon weiter unten (Start bei 1 - impactIn / fallSeconds)
	local startAlpha = 1 - impactIn / fallSeconds
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / impactIn
		local alpha = math.clamp(startAlpha + (1 - startAlpha) * t, 0, 1)
		local eased = alpha * alpha -- wird schneller
		local position = startPos + (target - startPos) * eased
		local spin = CFrame.Angles(os.clock() * 3, os.clock() * 2, 0)
		local cf = CFrame.new(position, position + direction) * spin
		rock.CFrame = cf
		glow.CFrame = cf
		if t >= 1 then
			if connection then
				connection:Disconnect()
				connection = nil
			end
			trail.Enabled = false
			smoke.Enabled = false
			rock.Transparency = 1
			glow.Transparency = 1
			fire.Enabled = false
			light.Enabled = false
			Debris:AddItem(rock, 3) -- Partikel ausklingen lassen
			doImpact()
		end
	end)
end

--- opts.displayOrder (Config/Monetization ui.meteorDisplayOrder).
function Meteor.init(opts: { [string]: any }?)
	options = opts or {}
end

return Meteor
