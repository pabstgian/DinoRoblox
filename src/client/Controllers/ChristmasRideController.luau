--!nonstrict
--[[
	ChristmasRideController – Santa-Schlitten und Rentier-Raptor zum Reiten (21.12.2026). Werte: Config/ChristmasRides.

	Vor dem Schlitten laufen 4 Rentier-Raptoren mit Zügeln (Config team). Am eigenen PC sind es die feinen, bewegten Modelle,
	am Handy und bei anderen Spielern die einfachen (ChristmasModels.reindeerLite).

	Der Server (ChristmasItemsService) setzt das Spieler-Attribut "XmasRide". Jeder Client baut dazu das Modell und stellt es
	jedes Bild unter die Figur (keine Physik, keine Kollision). Die eigene Figur lenkt man wie immer (Tastatur, Stick, Handy,
	Gamepad): sie fährt langsam an, fährt immer dorthin, wo sie hinschaut (weiche Bögen statt seitwärts), und wird in engen
	Kurven langsamer. Treppen und Stufen gehen ohne Abbremsen (drive).

	Haltung des Reiters (Hände an den Zügeln, Körper geht mit): Shared/Modules/RidePose, für alle nahen Reiter.

	Auf- und Absteigen: V / Steuerkreuz oben = Schlitten, G / Steuerkreuz rechts = Rentier, Knöpfe im HUD
	(ChristmasHudController) und "Ride" im Weihnachts-Shop.

	Öffentlich (mit Punkt): toggle(id), current(): string?, owns(id): boolean, available(): boolean
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rides = require(Shared:WaitForChild("Config"):WaitForChild("ChristmasRides"))
local Christmas = require(Shared.Config:WaitForChild("Christmas"))
local Models = require(Shared:WaitForChild("Modules"):WaitForChild("ChristmasModels"))
local DragonFlight = require(Shared.Modules:WaitForChild("DragonFlight"))
local RidePose = require(Shared.Modules:WaitForChild("RidePose"))
local DeviceMode = require(Shared.Modules:WaitForChild("DeviceMode"))
local Animations = require(Shared:WaitForChild("Animations"))
local Net = require(Shared:WaitForChild("Net"))

local ATTR = Rides.attribute
local SIT = { [Enum.HumanoidRigType.R15] = "rbxassetid://2506281703", [Enum.HumanoidRigType.R6] = "rbxassetid://178130996" }

local ChristmasRideController = {}

local localPlayer = Players.LocalPlayer
local folder
local rides = {} -- [Player] = Reiter-Eintrag
local driving = nil -- eigene Fahrt
local asking = false
local flyHintShown = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function controller(name)
	local module = script.Parent:FindFirstChild(name)
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local function bells(volume)
	local sounds = controller("SoundController")
	if sounds then
		pcall(sounds.play, "uncommon", { volume = volume, pitch = 1.35 })
	end
end

---------------------------------------------------------------------------
-- Modell unter dem Reiter
---------------------------------------------------------------------------
local function snowEmitter(parent, position, rate, spread)
	local attachment = Instance.new("Attachment")
	attachment.Position = position
	attachment.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightInfluence = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, -5, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = rate
	e.Enabled = false
	e.Parent = attachment
	return e
end

local function dropModel(ride)
	if ride.pose then
		ride.pose:release()
		ride.pose = nil
	end
	ride.saddle = nil
	for _, deer in ride.team do
		if deer.fine then
			pcall(Animations.detach, deer.model)
		end
		deer.model:Destroy()
	end
	ride.team = {}
	if ride.model then
		if ride.id == "Reindeer" then
			pcall(Animations.detach, ride.model)
		end
		ride.model:Destroy()
		ride.model = nil
	end
	ride.emitters = {}
	ride.level = nil
end

local function hook(parent, position)
	local attachment = Instance.new("Attachment")
	attachment.Position = position
	attachment.Parent = parent
	return attachment
end

--- Nächstes Rentier vor den Schlitten spannen (eines je Aufruf, damit nichts ruckelt). Rückgabe: true = noch nicht fertig.
local function addDeer(ride)
	local pairsOf = ride.def.team
	local index = #ride.team + 1
	if pairsOf == nil or ride.model == nil or ride.broken or index > #pairsOf * 2 then
		return false
	end
	local fine = ride.player == localPlayer and not DeviceMode.isPhone()
	local model = if fine then Models.reindeer(true, true) else Models.reindeerLite()
	if fine then
		Animations.attach(model, { profile = Models.prance(index * 1.7) })
		Animations.play(model, "Idle")
	end
	local side = if index % 2 == 1 then -1 else 1
	local deer = { model = model, fine = fine, pair = math.ceil(index / 2), side = side, walking = false, phase = index * 1.7 }
	if ride.level == "full" then
		-- Zügel: vom Schlitten zum ersten Paar, von dort zum zweiten
		local root = model.PrimaryPart
		deer.rein = hook(root, Vector3.new(0, 3, -2.6))
		local behind = ride.team[index - 2]
		local beam = Instance.new("Beam")
		beam.Attachment0 = if behind then behind.rein else hook(ride.model.PrimaryPart, Vector3.new(side * 0.8, 2.6, -2.5))
		beam.Attachment1 = deer.rein
		beam.Width0, beam.Width1 = 0.16, 0.16
		beam.Color = ColorSequence.new(Color3.fromHex("#E8B23A"))
		beam.LightInfluence = 1
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Parent = root
	end
	table.insert(ride.team, deer)
	model.Parent = folder
	return true
end

local function buildModel(ride, level)
	dropModel(ride)
	ride.level = level
	if level == "none" then
		return
	end
	local phone = DeviceMode.isPhone()
	local model
	if ride.def.module then
		-- eigenes Modul (Vertrag: Config/ChristmasRides)
		ride.custom = require(Shared.Modules:WaitForChild(ride.def.module))
		model = ride.custom.ride({ fine = ride.player == localPlayer and not phone, phone = phone, low = level == "low" })
	elseif ride.id == "Reindeer" then
		model = Models.reindeer(true)
		Animations.attach(model, { profile = Models.prance(0) })
		Animations.play(model, "Idle")
		ride.walking = false
		-- der Rumpf trägt den Sattel: seine Bewegung geht auf den Reiter über (RidePose)
		for _, j in model:GetDescendants() do
			if j:IsA("Motor6D") and j.Name == "Body" then
				ride.saddle = j
				break
			end
		end
		if level == "full" then
			ride.emitters = { snowEmitter(model.PrimaryPart, Vector3.new(0, 0.2, 0.6), if phone then 7 else 14, 50) }
		end
	else
		model = Models.weld(Models.sleigh({ rider = true, low = level == "low" }))
		if level == "full" then
			for _, x in { -1.12, 1.12 } do
				table.insert(ride.emitters, snowEmitter(model.PrimaryPart, Vector3.new(x, 0.15, 2.4), if phone then 8 else 18, 30))
			end
		end
	end
	model.Parent = folder
	ride.model = model
end

local function removeRide(player)
	local ride = rides[player]
	rides[player] = nil
	if ride then
		dropModel(ride)
	end
end

--- Boden an einer Stelle (von knapp über der Figur nach unten), nil = keiner
local function floorAt(ride, position, up)
	rayParams.FilterDescendantsInstances = { ride.humanoid.Parent, folder }
	local hit = Workspace:Raycast(position + Vector3.new(0, up, 0), Vector3.new(0, -up - 5, 0), rayParams)
	return if hit and hit.Normal.Y > 0.5 then hit.Position else nil
end

--- Richtung nach oben am Hang: Boden vor und hinter der Figur, so liegt das Gefährt auch auf Treppen schön an.
local function slopeAt(ride, ground, flat)
	local front, back = floorAt(ride, ground + flat * 2.3, 4), floorAt(ride, ground - flat * 2.3, 4)
	ride.grounded = front ~= nil or back ~= nil
	if front and back then
		local along = front - back
		if math.abs(along.Y) < 4.6 then
			return flat:Cross(Vector3.yAxis):Cross(along.Unit).Unit
		end
	end
	return Vector3.yAxis
end

--- Rentier: Drehpunkt auf Sattelhöhe, damit der Reiter am Hang und in der Kurve im Sattel bleibt
local SADDLE = 3.3

--- Modell unter die Figur stellen: Bodenneigung, leichtes Wippen, in Kurven neigen.
local function place(ride, dt, now)
	local root, humanoid = ride.root, ride.humanoid
	local def = ride.def
	local cf = root.CFrame
	local ground = cf.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	-- Boden (selten, nur nah)
	if ride.level == "full" and now >= ride.nextRay then
		ride.nextRay = now + 0.12
		ride.normal = if def.fly then Vector3.yAxis else slopeAt(ride, ground, flat)
	end
	local k = 1 - math.exp(-10 * dt)
	ride.up = ride.up:Lerp(ride.normal, 1 - math.exp(-8 * dt)).Unit
	-- Drehung je Sekunde -> Neigung
	local yaw = math.atan2(-flat.X, -flat.Z)
	local turn = (yaw - ride.yaw + math.pi) % (2 * math.pi) - math.pi
	ride.yaw = yaw
	-- Drehung (rad/s), geglättet: alles Weitere in der Kurve hängt daran
	ride.rate += (math.clamp(turn / math.max(dt, 1e-3), -5, 5) - ride.rate) * k
	local most = if def.fly then 0.3 else 0.24
	local roll = math.clamp(ride.rate * speed * (if def.fly then 0.0032 else 0.0022), -most, most)
	ride.roll += (roll - ride.roll) * (1 - math.exp(-6 * dt))
	ride.pitch += ((if def.fly then math.clamp(velocity.Y * 0.013, -0.2, 0.2) else 0) - ride.pitch) * (1 - math.exp(-5 * dt))
	local bob = if def.id == "Sleigh" and speed > 4 then math.sin(now * 13) * 0.05 else 0
	local info = nil
	if ride.custom then
		info = { speed = speed, turn = ride.rate, ground = ground, player = ride.player, own = ride.player == localPlayer }
		bob = if ride.custom.step then ride.custom.step(ride.model, dt, now, info) or 0 else 0
	end
	local target
	if def.id == "Reindeer" then
		local up = Vector3.yAxis:Lerp(ride.up, 0.65).Unit
		local saddle = ground + Vector3.new(0, SADDLE, 0)
		target = CFrame.lookAt(saddle, saddle + (flat - up * flat:Dot(up)), up) * CFrame.Angles(0, 0, ride.roll) * CFrame.new(0, bob - SADDLE, -def.seat)
	else
		target = CFrame.lookAt(ground, ground + (flat - ride.up * flat:Dot(ride.up)), ride.up) * CFrame.Angles(ride.pitch, 0, ride.roll) * CFrame.new(0, bob, -def.seat)
	end
	ride.model.PrimaryPart.CFrame = target
	if info and ride.custom.follow then
		ride.custom.follow(ride.model, dt, now, info)
	end

	-- Gespann: jedes Paar hängt am vorderen, in Kurven zieht es nach innen voraus
	if #ride.team > 0 then
		-- das vordere Paar geht zuerst in die Kurve, das hintere folgt
		local wish = math.clamp(ride.rate * 0.2, -0.4, 0.4)
		ride.bend += (wish - ride.bend) * (1 - math.exp(-6 * dt))
		local spot, level = ground, ground.Y
		for i, pair in def.team do
			local info = ride.pairs[i]
			if info == nil then
				info = { y = 0, goal = 0, next = 0, bend = 0 }
				ride.pairs[i] = info
			end
			info.bend += (wish * i - info.bend) * (1 - math.exp(-(3 + 2 * i) * dt))
			local dir = CFrame.Angles(0, yaw + info.bend, 0).LookVector
			local before = spot
			spot += dir * pair.forward
			if ride.level == "full" and now >= info.next then
				info.next = now + 0.12
				rayParams.FilterDescendantsInstances = { humanoid.Parent, folder }
				local from = Vector3.new(spot.X, level + 5, spot.Z)
				local hit = Workspace:Raycast(from, Vector3.new(0, -11, 0), rayParams)
				info.goal = if hit and hit.Normal.Y > 0.5 then hit.Position.Y - ground.Y else 0
			end
			info.y += (info.goal - info.y) * k
			spot = Vector3.new(spot.X, ground.Y + info.y, spot.Z)
			local line = CFrame.lookAt(before, spot)
			for _, deer in ride.team do
				if deer.pair == i and deer.model.PrimaryPart then
					-- 22.12.2026: Galopp wie Rentiere. Fein: Animations (prance), einfach: Models.hop im Takt von trot
					local hop = if deer.fine then CFrame.identity else Models.hop(deer.phase, math.clamp(speed / 18, 0, 1))
					deer.model.PrimaryPart.CFrame = CFrame.new(spot) * line.Rotation * CFrame.new(deer.side * pair.side, 0, 0) * CFrame.Angles(0, ride.bend * 0.25, ride.roll * 0.8) * hop
				end
			end
		end
		for _, deer in ride.team do
			if deer.fine then
				local walking = speed > 2
				if walking ~= deer.walking then
					deer.walking = walking
					Animations.play(deer.model, if walking then "Walk" else "Idle")
				end
				Animations.setMoveSpeed(deer.model, speed)
				Animations.setSteer(deer.model, ride.bend * 1.2)
			else
				deer.phase += dt * math.min(speed * 0.35, 9)
				Models.trot(deer.model, deer.phase, math.clamp(speed / 18, 0, 1), ride.bend)
			end
		end
	end

	local moving = speed > 5 and ride.grounded ~= false
	if moving ~= ride.moving then
		ride.moving = moving
		for _, e in ride.emitters do
			e.Enabled = moving
		end
	end
	if def.id == "Reindeer" then
		local walking = speed > 2
		if walking ~= ride.walking then
			ride.walking = walking
			Animations.play(ride.model, if walking then "Walk" else "Idle")
		end
		Animations.setMoveSpeed(ride.model, speed)
		ride.bend += (math.clamp(ride.rate * 0.17, -0.55, 0.55) - ride.bend) * (1 - math.exp(-7 * dt))
		Animations.setSteer(ride.model, ride.bend)
	end
	-- Glöckchen: nur beim eigenen Anfahren nach einer Pause, kurz und leise
	if driving and driving.ride == ride then
		if speed > 8 then
			if now - ride.lastMove > 6 then
				bells(0.18)
			end
			ride.lastMove = now
		end
	end
end

--- Leinen vom Zaumzeug in die Hände, dazwischen das Stück, das die Hände verbindet
local function addReins(ride)
	local left, right = ride.pose.hands[-1], ride.pose.hands[1]
	local function line(from, to, sag, width)
		if from == nil or to == nil then
			return
		end
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = from, to
		beam.Width0, beam.Width1 = width, width
		beam.CurveSize0, beam.CurveSize1 = sag, 0
		beam.Color = ColorSequence.new(Color3.fromHex("#7A1A1A"))
		beam.LightInfluence = 1
		beam.FaceCamera = true
		beam.Segments = if sag > 0 then 8 else 1
		beam.Parent = ride.model.PrimaryPart
	end
	line(ride.model:FindFirstChild("ReinL", true), left, 0.45, 0.13)
	line(ride.model:FindFirstChild("ReinR", true), right, 0.45, 0.13)
	line(left, right, 0, 0.13)
end

--- Haltung der Reiter, nach dem Animator (PreSimulation)
local function poseAll(dt)
	for _, ride in rides do
		if ride.model and ride.level == "full" and ride.root.Parent and ride.humanoid.Health > 0 then
			local own = ride.id == "Reindeer"
			if ride.pose == nil then
				ride.pose = RidePose.new(ride.humanoid.Parent, ride.humanoid, ride.root, own)
				if own then
					addReins(ride)
				end
			end
			local bob, pitch = 0, ride.pitch
			if ride.saddle then
				local saddle = ride.saddle.Transform
				bob = saddle.Position.Y
				pitch = saddle:ToOrientation() * 0.6
			end
			local velocity = ride.root.AssemblyLinearVelocity
			ride.pose:step(dt, { bob = bob, pitch = pitch, roll = ride.roll, steer = ride.bend, speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude })
		end
	end
end

---------------------------------------------------------------------------
-- Eigene Fahrt
---------------------------------------------------------------------------
local DRIVE_STEP = "ChristmasRideDrive"
local controls = nil

--- Wunschrichtung in der Welt (Tastatur, Stick, Handy), Länge 0 = keine Eingabe. Direkt aus den Roblox-Steuerungen, weil
--- die Figur selbst nicht dorthin läuft, sondern dorthin, wo sie hinschaut (drive).
local function wishDirection(d)
	if controls == nil then
		local ok, found = pcall(function()
			return require(localPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 2)):GetControls()
		end)
		controls = if ok and found then found else false
	end
	local wish = d.humanoid.MoveDirection
	if controls then
		wish = controls:GetMoveVector()
		local active = controls.activeController
		local camera = Workspace.CurrentCamera
		if camera and not (active and active.IsMoveVectorCameraRelative and not active:IsMoveVectorCameraRelative()) then
			local _, yaw = camera.CFrame:ToOrientation()
			wish = CFrame.Angles(0, yaw, 0) * wish
		end
	end
	wish = Vector3.new(wish.X, 0, wish.Z)
	return if wish.Magnitude > 0.1 then wish.Unit else Vector3.zero
end

local function stopDriving()
	local d = driving
	driving = nil
	if d == nil then
		return
	end
	if d.track then
		d.track:Stop(0.15)
		d.track:Destroy()
	end
	RunService:UnbindFromRenderStep(DRIVE_STEP)
	d.align:Destroy()
	d.attachment:Destroy()
	if d.flight then
		d.flight:stop()
	end
	if d.humanoid.Parent then
		d.humanoid.AutoRotate = true
		d.humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, d.climbing)
		d.humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed
	end
end

local drive

local function startDriving(ride)
	stopDriving()
	local humanoid, root = ride.humanoid, ride.root
	local attachment = Instance.new("Attachment")
	attachment.Name = "XmasRide"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e7
	align.MaxAngularVelocity = 30
	align.Responsiveness = 90
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	align.CFrame = CFrame.Angles(0, yaw, 0)
	align.Parent = root
	humanoid.AutoRotate = false
	-- an steilen Treppen nicht ins Klettern fallen (das ist sehr langsam)
	local climbing = humanoid:GetStateEnabled(Enum.HumanoidStateType.Climbing)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	local track = nil
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = SIT[humanoid.RigType]
		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
		if ok then
			track = loaded
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = true
			track:Play(0.15)
		end
	end
	driving = { ride = ride, humanoid = humanoid, root = root, attachment = attachment, align = align, track = track, speed = 0, nextLook = 0, limit = math.huge,
		heading = yaw, spin = 0, climbing = climbing, nextStep = 0, rise = 0 }
	-- gleich nach der Roblox-Steuerung (Input), damit unsere Richtung gilt
	RunService:BindToRenderStep(DRIVE_STEP, Enum.RenderPriority.Input.Value + 1, function(dt)
		if driving then
			drive(driving, math.min(dt, 0.1))
		end
	end)
	if ride.def.fly then
		driving.flight = DragonFlight.start(root, ride.def, folder, DeviceMode.isPhone())
		-- Tasten einmal je Sitzung zeigen (am Handy gibt es Knöpfe)
		if not flyHintShown and not UserInputService.TouchEnabled then
			flyHintShown = true
			local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
			pcall(function()
				require(script.Parent.Parent.UI.Kit).toast(if gamepad then Rides.texts.flyKeysGamepad else Rides.texts.flyKeys, "info")
			end)
		end
	end
	bells(0.25)
end

local function wrap(angle)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function drive(d, dt)
	local def, root = d.ride.def, d.root
	local now = os.clock()
	local wish = wishDirection(d)
	local moving = wish.Magnitude > 0

	-- Lenken: die Drehung schwillt an und ab, statt sofort umzuspringen
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	if math.abs(wrap(yaw - d.heading)) > 1 then
		d.heading, d.spin = yaw, 0 -- von aussen gedreht (Teleport)
	end
	local top = math.rad(def.turn)
	local ramp = top * def.ease
	local off = if moving then wrap(math.atan2(-wish.X, -wish.Z) - d.heading) else 0
	local want = math.sign(off) * math.min(top, math.abs(off) * def.ease * 1.6, math.sqrt(1.5 * ramp * math.abs(off)))
	d.spin += math.clamp(want - d.spin, -ramp * dt, ramp * dt)
	d.heading = wrap(d.heading + d.spin * dt)
	d.align.CFrame = CFrame.Angles(0, d.heading, 0)
	local forward = Vector3.new(-math.sin(d.heading), 0, -math.cos(d.heading))

	-- Tempo: geradeaus voll, je mehr er noch drehen muss, desto langsamer; ohne Eingabe kurz ausrollen
	local goal = 0
	if moving then
		goal = def.speed * (0.38 + 0.62 * math.max(math.cos(off), 0))
		if d.speed < 10 then
			d.speed = 10
		end
		-- vor Wänden bremsen, damit das Gespann nicht hineinläuft. Treppen sind keine Wand: dort steigt der Boden schon davor.
		if def.reach and not d.flight then
			if now >= d.nextLook then
				d.nextLook = now + 0.1
				rayParams.FilterDescendantsInstances = { d.humanoid.Parent, folder }
				local hit = Workspace:Raycast(root.Position, forward * def.reach, rayParams)
				local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
				local wall = hit ~= nil and math.abs(hit.Normal.Y) < 0.4 and not (model and model:FindFirstChildOfClass("Humanoid"))
				if wall then
					local before = floorAt(d.ride, hit.Position - forward * math.min(2, hit.Distance * 0.5), 1)
					local feet = root.Position.Y - d.humanoid.HipHeight - root.Size.Y / 2
					wall = before == nil or before.Y - feet < 1.4
				end
				d.limit = if wall then math.max((hit.Distance - 9) * 3.2, 10) else math.huge
			end
			goal = math.min(goal, d.limit)
		end
	end
	local change = def.accel * dt * (if goal < d.speed then 2.6 else 1)
	d.speed += math.clamp(goal - d.speed, -change, change)
	d.humanoid.WalkSpeed = math.max(d.speed, 1)

	if d.flight then
		localPlayer:Move(Vector3.zero, false)
		d.flight:step(dt, moving, d.speed)
		return
	end
	localPlayer:Move(if d.speed > 2 then forward else Vector3.zero, false)

	-- Stufen: den Schwung mit nach oben nehmen, sonst bleibt die Figur an jeder Kante hängen
	if d.speed > 6 then
		if now >= d.nextStep then
			d.nextStep = now + 0.05
			local feet = root.Position.Y - d.humanoid.HipHeight - root.Size.Y / 2
			local ahead = floorAt(d.ride, root.Position + forward * 2.6, 2)
			d.rise = if ahead then ahead.Y - feet else 0
		end
		if d.rise > 0.45 and d.rise < 3.6 then
			local velocity = root.AssemblyLinearVelocity
			local up = math.min(d.rise / 2.6 * d.speed, 34)
			local soft = 1 - math.exp(-16 * dt)
			local level = Vector3.new(velocity.X, 0, velocity.Z):Lerp(forward * d.speed, soft)
			root.AssemblyLinearVelocity = level + Vector3.new(0, if velocity.Y < up then velocity.Y + (up - velocity.Y) * soft else velocity.Y, 0)
		end
	else
		d.rise = 0
	end
end

---------------------------------------------------------------------------
-- Wer reitet gerade?
---------------------------------------------------------------------------
local function levelFor(ride)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - ride.root.Position).Magnitude else 0
	local view = Rides.view
	if ride.player == localPlayer then
		return "full"
	elseif distance > view.hideDistance then
		return "none"
	end
	local near = if DeviceMode.isPhone() then view.lowDistancePhone else view.lowDistance
	return if distance > near * (if ride.level == "low" then 0.9 else 1) then "low" else "full"
end

local function sync(player)
	local id = player:GetAttribute(ATTR)
	local def = Rides.byId[id]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local ride = rides[player]
	if def == nil or humanoid == nil or root == nil then
		if ride then
			removeRide(player)
		end
		if player == localPlayer then
			stopDriving()
		end
		return
	end
	if ride and ride.id == id and ride.root == root then
		return
	end
	removeRide(player)
	ride = {
		player = player, id = id, def = def, humanoid = humanoid, root = root, model = nil, emitters = {}, level = nil,
		up = Vector3.yAxis, normal = Vector3.yAxis, yaw = 0, roll = 0, nextRay = 0, lastMove = os.clock(), moving = false,
		team = {}, pairs = {}, bend = 0, rate = 0, pitch = 0,
	}
	rides[player] = ride
	if player == localPlayer then
		startDriving(ride)
	end
end

local function step(dt)
	local now = os.clock()
	for player, ride in rides do
		if ride.root.Parent == nil then
			removeRide(player)
		elseif ride.model then
			place(ride, dt, now)
		end
	end
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------
function ChristmasRideController.current()
	return localPlayer:GetAttribute(ATTR)
end

function ChristmasRideController.owns(id)
	return localPlayer:GetAttribute(Christmas.ownedPrefix .. id) == true
end

--- Kann man gerade aufsteigen (nicht im Kampf, keine Kampf-Ansicht, keine Ei-Vorschau)?
function ChristmasRideController.available()
	return localPlayer:GetAttribute("InBattle") ~= true and localPlayer:GetAttribute("BattleViewOpen") ~= true
		and localPlayer:GetAttribute("InBossRaid") ~= true and localPlayer.PlayerGui:GetAttribute("DinosaurrEggPreview") ~= true
end

local function ask(id)
	if asking then
		return
	end
	asking = true
	task.spawn(function()
		local ok, answer = pcall(function()
			return Net.func("ChristmasItems", "Ride"):InvokeServer(id)
		end)
		asking = false
		if ok and type(answer) == "table" and answer.ok ~= true and answer.message then
			local Kit = require(script.Parent.Parent.UI.Kit)
			pcall(Kit.toast, answer.message, "info")
		end
	end)
end

--- Auf- oder absteigen. Auf dem anderen Reittier: gleich wechseln.
function ChristmasRideController.toggle(id)
	if ChristmasRideController.current() == id then
		ask(nil)
	elseif Rides.byId[id] and Rides.fits(localPlayer, Rides.byId[id]) and ChristmasRideController.owns(id) and ChristmasRideController.available() then
		ask(id)
	end
end

function ChristmasRideController:Start()
	folder = Instance.new("Folder")
	folder.Name = "ChristmasRides"
	folder.Parent = Workspace

	local context = Instance.new("InputContext")
	context.Name = "ChristmasRideInputs"
	for _, def in Rides.list do
		local action = Instance.new("InputAction")
		action.Name = def.id
		action.Type = Enum.InputActionType.Bool
		for _, key in { def.key, def.gamepad } do
			local binding = Instance.new("InputBinding")
			binding.Name = key.Name
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Parent = context
		action.Pressed:Connect(function()
			if UserInputService:GetFocusedTextBox() == nil then
				ChristmasRideController.toggle(def.id)
			end
		end)
	end
	context.Parent = localPlayer

	local function watch(player)
		player:GetAttributeChangedSignal(ATTR):Connect(function()
			sync(player)
		end)
		sync(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(removeRide)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- Kampf-Ansicht kennt nur der Client: selber absteigen
	for _, name in { "BattleViewOpen", "InBattle" } do
		localPlayer:GetAttributeChangedSignal(name):Connect(function()
			if ChristmasRideController.current() and localPlayer:GetAttribute(name) == true then
				ask(nil)
			end
		end)
	end
	RunService.RenderStepped:Connect(step)
	RunService.PreSimulation:Connect(poseAll)
	-- Modelle bauen und nach Abstand wechseln, höchstens eines je Durchgang
	while true do
		for _, player in Players:GetPlayers() do
			if player:GetAttribute(ATTR) ~= nil or rides[player] then
				sync(player)
			end
		end
		for _, ride in rides do
			local level = levelFor(ride)
			if level ~= ride.level and ride.root.Parent then
				local ok, err = pcall(buildModel, ride, level)
				if not ok then
					warn(`[ChristmasRide] {err}`)
				end
				break
			elseif ride.root.Parent then
				local ok, more = pcall(addDeer, ride)
				if ok and more then
					break
				elseif not ok then
					ride.broken = true
					warn(`[ChristmasRide] {more}`)
				end
			end
		end
		task.wait(0.1)
	end
end

return ChristmasRideController
