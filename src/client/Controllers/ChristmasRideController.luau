--!nonstrict
--[[
	ChristmasRideController – Santa-Schlitten und Rentier-Raptor zum Reiten (21.12.2026). Werte: Config/ChristmasRides.

	Vor dem Schlitten laufen 4 Rentier-Raptoren mit Zügeln (Config team). Am eigenen PC sind es die feinen, bewegten Modelle,
	am Handy und bei anderen Spielern die einfachen (ChristmasModels.reindeerLite).

	Der Server (ChristmasItemsService) setzt das Spieler-Attribut "XmasRide". Jeder Client baut dazu das Modell und stellt es
	jedes Bild unter die Figur (keine Physik, keine Kollision). Die eigene Figur lenkt man wie immer (Tastatur, Stick, Handy,
	Gamepad): sie fährt langsam an, fährt immer dorthin, wo sie hinschaut (weiche Bögen statt seitwärts), und wird in engen
	Kurven langsamer. Treppen und Stufen sind eine Rampe (22.12.2026): profile misst den Boden vor und hinter der Figur und
	legt eine Linie auf die Stufenkanten, track glättet sie. Die eigene Figur läuft dort auf einer unsichtbaren Platte (drive),
	Schlitten, Rentier und Gespann neigen sich nach derselben Linie.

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

--- Was die Boden-Strahlen nicht sehen: Figur und Gefährte (eigener Drachen-Schlitten: auch andere Figuren, Begleiter, Geschenke)
local function aim(ride)
	rayParams.FilterDescendantsInstances = ride.loose or { ride.humanoid.Parent, folder }
end

--- Boden an einer Stelle (von knapp über der Figur nach unten), nil = keiner
local function floorAt(ride, position, up)
	aim(ride)
	local hit = Workspace:Raycast(position + Vector3.new(0, up, 0), Vector3.new(0, -up - 5, 0), rayParams)
	return if hit and hit.Normal.Y > 0.5 then hit.Position else nil
end

---------------------------------------------------------------------------
-- Treppen als Rampe
---------------------------------------------------------------------------
--- So weit vor und hinter der Stelle wird gemessen, in so vielen Schritten je Seite; höchste Stufe, die noch zählt
local REACH, PARTS, STEP = 6.3, 7, 3.6

--- Höhe des Bodens, gesucht von y + STEP bis y - STEP. nil = Wand, Abgrund oder zu steil.
local function groundAt(x, y, z, up)
	local hit = Workspace:Raycast(Vector3.new(x, y + up, z), Vector3.new(0, -up - STEP - 0.1, 0), rayParams)
	return if hit and hit.Normal.Y > 0.5 and math.abs(hit.Position.Y - y) <= STEP then hit.Position.Y else nil
end

--- Rampe über den Boden an `origin` in Richtung dir: Höhe, Steigung (Studs je Stud), uneben. Gewichtete Gerade durch den
--- Boden (die Mitte zählt am meisten, darum kommen neue Stufen weich dazu), dann so weit gehoben, dass sie auf den
--- Stufenkanten liegt. nil = kein Boden.
local function profile(ride, origin, dir)
	aim(ride)
	-- zweiter Versuch von weiter oben: das Gespann ist auf steilen Treppen schon höher als gedacht
	local middle = groundAt(origin.X, origin.Y, origin.Z, 2.5) or groundAt(origin.X, origin.Y + 4, origin.Z, 3)
	-- schmale Fugen zwischen den Stufen der Tribüne sind keine Kante (Drachen-Schlitten)
	local gap = if ride.def.fly then 0.8 else nil
	if middle == nil and gap then
		middle = groundAt(origin.X + dir.X * gap, origin.Y, origin.Z + dir.Z * gap, 2.5) or groundAt(origin.X - dir.X * gap, origin.Y, origin.Z - dir.Z * gap, 2.5)
	end
	if middle == nil then
		return nil
	end
	local size = REACH / PARTS
	local points = { { 0, middle } }
	local low, high = middle, middle
	for side = -1, 1, 2 do
		local last = middle
		local blocked = false
		for i = 1, PARTS do
			local u = side * i * size
			local y = if blocked then nil else groundAt(origin.X + dir.X * u, last, origin.Z + dir.Z * u, STEP + 0.1)
			if y == nil and gap and not blocked then
				y = groundAt(origin.X + dir.X * (u + side * gap), last, origin.Z + dir.Z * (u + side * gap), STEP + 0.1)
			end
			if y == nil then
				blocked = true -- dahinter gilt die letzte Höhe
				y = last
			elseif math.abs(y - last) > 0.3 then
				-- Kante genau suchen, sonst zittert die Rampe
				local a, b, ya, yb = u - side * size, u, last, y
				for _ = 1, 2 do
					local m = (a + b) / 2
					local ym = groundAt(origin.X + dir.X * m, last, origin.Z + dir.Z * m, STEP + 0.1) or ya
					if math.abs(ym - ya) < math.abs(ym - yb) then
						a, ya = m, ym
					else
						b, yb = m, ym
					end
				end
				table.insert(points, { a, ya })
				table.insert(points, { b, yb })
			end
			table.insert(points, { u, y })
			low, high = math.min(low, y), math.max(high, y)
			last = y
		end
	end
	if high - low < 0.02 then
		return middle, 0, false
	end
	table.sort(points, function(a, b)
		return a[1] < b[1]
	end)
	local w0, wu, wy, wuu, wuy = 0, 0, 0, 0, 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local u, y = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 - middle
		local w = (1 - math.abs(u) / REACH) * (b[1] - a[1])
		w0 += w
		wu += w * u
		wy += w * y
		wuu += w * u * u
		wuy += w * u * y
	end
	local slope = (w0 * wuy - wu * wy) / (w0 * wuu - wu * wu)
	local height = (wy - slope * wu) / w0
	local lift = 0
	for _, point in points do
		local near = math.clamp((REACH - math.abs(point[1])) / (REACH - 2), 0, 1)
		lift = math.max(lift, (point[2] - middle - height - slope * point[1]) * near)
	end
	return middle + height + lift, slope, high - low > 0.3
end

local function newTrack()
	return { h = 0, rate = 0, goal = nil, slope = 0, tilt = 0, uneven = false, next = 0 }
end

--- Rampe eines Gefährts verfolgen: zwischen den Messungen läuft sie mit der Fahrt weiter. Ruhige Werte: h = Höhe, tilt =
--- Steigung, rate = so schnell steigt h gerade (Studs/s).
local function track(ride, t, origin, dir, speed, dt, now, every)
	if now >= t.next or (t.goal and math.abs(t.goal - origin.Y) > 9) then
		t.next = now + every
		local height, slope, uneven = profile(ride, origin, dir)
		if height and (t.goal == nil or math.abs(t.h - height) > 9) then
			t.h = height
		end
		t.goal, t.slope, t.uneven = height, slope or 0, uneven or false
	elseif t.goal then
		t.goal += t.slope * speed * dt
	end
	t.tilt += (t.slope - t.tilt) * (1 - math.exp(-14 * dt))
	if t.goal then
		local before = t.h
		t.h += t.tilt * speed * dt
		t.h += (t.goal - t.h) * (1 - math.exp(-12 * dt))
		t.rate = (t.h - before) / math.max(dt, 1e-3)
	else
		t.rate = 0
	end
end

--- Flug-Gefährt: 1 = steht am Boden (Drachen laufen), 0 = fliegt. Jeder Client misst selbst, darum sehen es alle.
local function walkOf(ride, ground, dt, now)
	if now >= (ride.nextFloor or 0) then
		ride.nextFloor = now + (if ride.level == "full" then 0.1 else 0.3)
		local hit = floorAt(ride, ground, 3)
		ride.floorY = hit and hit.Y
	end
	local floor = ride.floorY
	if floor and ride.ramp.goal and math.abs(ride.ramp.h - floor) < 3 then
		floor = math.max(floor, ride.ramp.h) -- auf der Treppe steht er auf den Kanten, nicht auf den Stufen
	end
	local goal = if floor then math.clamp((3.2 - (ground.Y - floor)) / 2.6, 0, 1) else 0
	ride.walk = (ride.walk or 0) + (goal - (ride.walk or 0)) * (1 - math.exp(-8 * dt))
	return if ride.walk < 0.004 then 0 else ride.walk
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
	local walk = if def.fly then walkOf(ride, ground, dt, now) else 0
	-- Boden: eigene Rampe rechnet drive, nahe Spieler hier, weit weg reicht die Bewegung der Figur
	local ramp = ride.ramp
	local forth = velocity:Dot(flat)
	local own = driving ~= nil and driving.ride == ride
	if def.fly then
		-- 22.12.2026: gelandet dieselbe Rampe wie beim Santa-Schlitten; die eigene rechnet drive
		if ride.level ~= "full" then
			local slope = if walk > 0.5 and speed > 5 then math.clamp(velocity.Y / speed, -1, 1) else 0
			ramp.tilt += (slope - ramp.tilt) * (1 - math.exp(-6 * dt))
		elseif not own then
			if walk > 0 and ride.floorY then
				track(ride, ramp, Vector3.new(ground.X, math.min(ground.Y, ride.floorY + 2), ground.Z), flat, forth, dt, now, 0.06)
			else
				ramp.goal, ramp.tilt = nil, ramp.tilt * math.exp(-8 * dt)
			end
		end
		ride.normal = (Vector3.yAxis - flat * ramp.tilt * walk).Unit
		ride.grounded = true
	else
		if ride.level ~= "full" then
			local slope = if speed > 5 then math.clamp(velocity.Y / speed, -1, 1) else 0
			ramp.tilt += (slope - ramp.tilt) * (1 - math.exp(-6 * dt))
		elseif not (driving and driving.ride == ride) then
			track(ride, ramp, ground, flat, forth, dt, now, 0.05)
		end
		ride.normal = (Vector3.yAxis - flat * ramp.tilt).Unit
		ride.grounded = ride.level ~= "full" or ramp.goal ~= nil
	end
	local k = 1 - math.exp(-10 * dt)
	ride.up = ride.up:Lerp(ride.normal, 1 - math.exp(-(if def.fly then 12 else 16) * dt)).Unit
	-- Drehung je Sekunde -> Neigung
	local yaw = math.atan2(-flat.X, -flat.Z)
	local turn = (yaw - ride.yaw + math.pi) % (2 * math.pi) - math.pi
	ride.yaw = yaw
	-- Drehung (rad/s), geglättet: alles Weitere in der Kurve hängt daran
	ride.rate += (math.clamp(turn / math.max(dt, 1e-3), -5, 5) - ride.rate) * k
	local most = if def.fly then 0.3 else 0.24
	local roll = math.clamp(ride.rate * speed * (if def.fly then 0.0032 else 0.0022), -most, most)
	roll *= 1 - walk * 0.75
	ride.roll += (roll - ride.roll) * (1 - math.exp(-6 * dt))
	ride.pitch += ((if def.fly then math.clamp(velocity.Y * 0.013, -0.2, 0.2) * (1 - walk) else 0) - ride.pitch) * (1 - math.exp(-5 * dt))
	local bob = if def.id == "Sleigh" and speed > 4 then math.sin(now * 13) * 0.05 else 0
	local info = nil
	if ride.custom then
		info = { speed = speed, turn = ride.rate, ground = ground, player = ride.player, own = ride.player == localPlayer,
			walk = walk, tilt = ramp.tilt * walk,
			-- Rampe unter einem Drachen: Höhe (nil = kein Boden), Steigung. store = eigene Tabelle je Drache
			ramp = function(store, position, dir)
				if ride.level ~= "full" then
					local hit = floorAt(ride, position, 4)
					return hit and hit.Y, ramp.tilt
				end
				local state = store.track
				if state == nil then
					state = newTrack()
					store.track = state
				end
				track(ride, state, position, dir, forth, dt, now, if own then 0.04 else 0.08)
				return if state.goal then state.h else nil, state.tilt
			end,
			-- so weit kann ein Drache von hier am Boden laufen
			free = function(position, dir, reach)
				aim(ride)
				return DragonFlight.reach(rayParams, position, dir, reach)
			end }
		bob = if ride.custom.step then ride.custom.step(ride.model, dt, now, info) or 0 else 0
	end
	local target
	if def.id == "Reindeer" then
		-- der Körper geht etwas weniger mit als die Treppe; dafür steht er ein wenig höher, damit kein Fuss in einer Stufe steckt
		local up = Vector3.yAxis:Lerp(ride.up, 0.8).Unit
		local saddle = ground + Vector3.new(0, SADDLE + math.min(math.abs(ramp.tilt) * 0.25, 0.3), 0)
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
		local spot, tilt = ground, ramp.tilt
		local every = if driving and driving.ride == ride then 0.03 else 0.06
		for i, pair in def.team do
			local info = ride.pairs[i]
			if info == nil then
				info = { bend = 0, ramp = newTrack() }
				ride.pairs[i] = info
			end
			info.bend += (wish * i - info.bend) * (1 - math.exp(-(3 + 2 * i) * dt))
			local dir = CFrame.Angles(0, yaw + info.bend, 0).LookVector
			spot += dir * pair.forward
			-- 22.12.2026: jedes Paar läuft auf seiner eigenen Rampe über die Stufen
			local own = info.ramp
			local guess = spot.Y + tilt * pair.forward -- hier müsste das Paar nach der Steigung dahinter stehen
			if ride.level == "full" then
				local y = if own.goal and math.abs(own.h - guess) < 9 then own.h else guess
				track(ride, own, Vector3.new(spot.X, y, spot.Z), dir, forth, dt, now, every)
			else
				own.goal, own.tilt = nil, tilt
			end
			if own.goal == nil then
				own.h = guess
			end
			tilt = own.tilt
			spot = Vector3.new(spot.X, own.h, spot.Z)
			local line = CFrame.lookAt(spot, spot + dir + Vector3.new(0, own.tilt, 0))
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
			-- am Hang und auf Treppen lehnt sich der Reiter mit dem Gefährt
			pitch += math.clamp(math.atan(ride.ramp.tilt) * (if own then 0.4 else 0.6), -0.45, 0.45) * (if ride.def.fly then ride.walk or 0 else 1)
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
	d.plate:Destroy()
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
	-- unsichtbare Platte unter der Figur, nur auf Treppen und Hängen fest. Nur dieser Client kennt sie; im Ordner der
	-- Gefährte, darum sehen die Boden-Strahlen sie nicht.
	local plate = Instance.new("Part")
	plate.Name = "RideRamp"
	plate.Anchored = true
	plate.CanCollide, plate.CanTouch = false, false
	plate.CastShadow = false
	plate.Transparency = 1
	plate.Size = Vector3.new(5, 0.4, 9)
	plate.CFrame = root.CFrame * CFrame.new(0, -60, 0)
	plate.Parent = folder
	driving = { plate = plate, ride = ride, humanoid = humanoid, root = root, attachment = attachment, align = align, track = track, speed = 0, nextLook = 0, limit = math.huge,
		heading = yaw, spin = 0, climbing = climbing }
	-- gleich nach der Roblox-Steuerung (Input), damit unsere Richtung gilt
	RunService:BindToRenderStep(DRIVE_STEP, Enum.RenderPriority.Input.Value + 1, function(dt)
		if driving then
			drive(driving, math.min(dt, 0.1))
		end
	end)
	if ride.def.fly then
		driving.flight = DragonFlight.start(root, ride.def, folder, DeviceMode.isPhone())
		-- Steuerung einmal je Sitzung zeigen
		if not flyHintShown then
			flyHintShown = true
			local input = UserInputService.PreferredInput
			local text = if input == Enum.PreferredInput.Gamepad then Rides.texts.flyKeysGamepad
				elseif input == Enum.PreferredInput.Touch then Rides.texts.flyKeysTouch
				else Rides.texts.flyKeys
			pcall(function()
				require(script.Parent.Parent.UI.Kit).toast(text, "info")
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
	local input = wishDirection(d)
	local moving = input.Magnitude > 0
	-- gelandet schräg an einer Wand: an ihr entlang lenken
	local wish = if moving and d.flight and d.flight.landed and d.flight.along then d.flight.along else input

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
		-- gelandet laufen die Drachen, darum langsamer als im Flug
		local landed = d.flight ~= nil and d.flight.landed
		local most = if landed then def.fly.ground else def.speed
		-- 22.12.2026 (Wunsch des Nutzers): am Boden bremst der Drachen-Schlitten in Kurven fast nicht
		local least = if landed then def.fly.curve else 0.38
		goal = most * (least + (1 - least) * math.max(math.cos(off), 0))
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
					-- auf der Treppe steht vorne immer eine Stufe: was die Rampe trifft, ist keine Wand
					local ramp = d.ride.ramp
					if wall and ramp.uneven and ramp.slope > 0.2 and hit.Position.Y < ramp.h + ramp.slope * hit.Distance + 1.2 then
						wall = false
					end
				end
				d.limit = if wall then math.max((hit.Distance - 9) * 3.2, 10) else math.huge
			end
			goal = math.min(goal, d.limit)
		end
	end
	local change = def.accel * dt * (if goal < d.speed then 2.6 else 1)
	d.speed += math.clamp(goal - d.speed, -change, change)
	if d.flight then
		d.humanoid.WalkSpeed = math.max(d.speed, 1)
		localPlayer:Move(Vector3.zero, false)
		local flight, ramp = d.flight, d.ride.ramp
		local at = root.Position
		local from = flight:rampFrom(at.Y - d.humanoid.HipHeight - root.Size.Y / 2)
		if from then
			d.ride.loose = flight.loose
			track(d.ride, ramp, Vector3.new(at.X, from, at.Z), forward, root.AssemblyLinearVelocity:Dot(forward), dt, now, if ramp.uneven then 0 else 0.03)
		else
			ramp.goal, ramp.next, ramp.tilt = nil, 0, ramp.tilt * math.exp(-8 * dt)
		end
		flight:step(dt, moving, d.speed, { wish = input, ramp = ramp })
		return
	end

	-- Treppen: die Figur fährt auf einer unsichtbaren Rampe über die Stufenkanten, hoch und runter gleich ruhig
	local ramp = d.ride.ramp
	local velocity = root.AssemblyLinearVelocity
	local feet = root.Position.Y - d.humanoid.HipHeight - root.Size.Y / 2
	track(d.ride, ramp, Vector3.new(root.Position.X, feet, root.Position.Z), forward, velocity:Dot(forward), dt, now, if ramp.uneven then 0 else 0.03)
	local on = ramp.goal ~= nil and ramp.uneven and math.abs(feet - ramp.h) < 2.5
	-- am Hang ist der Weg länger als von oben gesehen, darum steil etwas weniger Tempo nach vorne
	local ahead = d.speed * (if on then math.max(1 / math.sqrt(1 + ramp.tilt * ramp.tilt), 0.72) else 1)
	d.humanoid.WalkSpeed = math.max(ahead, 1)
	localPlayer:Move(if d.speed > 2 then forward else Vector3.zero, false)
	if on then
		local spot = Vector3.new(root.Position.X, ramp.h, root.Position.Z)
		d.plate.CFrame = CFrame.lookAt(spot, spot + forward + Vector3.new(0, ramp.tilt, 0)) * CFrame.new(0, -0.2, 0)
		if d.speed > 6 then
			local climb = math.clamp(ramp.rate + (ramp.h - feet) * 12, -65, 65)
			if velocity.Y < climb + 16 then -- darüber: er springt gerade
				local soft = 1 - math.exp(-16 * dt)
				local level = Vector3.new(velocity.X, 0, velocity.Z):Lerp(forward * ahead, soft)
				root.AssemblyLinearVelocity = level + Vector3.new(0, velocity.Y + (climb - velocity.Y) * (1 - math.exp(-45 * dt)), 0)
			end
		end
	end
	if d.plate.CanCollide ~= on then
		d.plate.CanCollide = on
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
		team = {}, pairs = {}, bend = 0, rate = 0, pitch = 0, ramp = newTrack(),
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
