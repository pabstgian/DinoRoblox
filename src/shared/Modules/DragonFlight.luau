--!nonstrict
--[[
	DragonFlight – eigener Flug des Drachen-Schlittens (nur Client). Aufgerufen vom ChristmasRideController; Werte: `fly` im
	Eintrag DragonSleigh (Config/ChristmasRides), Grenzen: RideBounds, sichtbarer Schleier: RideVeil.

	Lenken wie immer (Tastatur, Stick, Handy). Steigen/Sinken (22.12.2026, Wunsch des Nutzers): in Fahrt mit der Kamera nach
	oben oder unten schauen (fly.sight), die normale Sicht hält die Höhe. Dazu weiterhin Leertaste / C, Gamepad R2 / L2,
	Handy: zwei Knöpfe im HUD (ChristmasHudController ruft DragonFlight.press auf). Decke: fly.high über dem Platz.

	Landen (22.12.2026): Wer sinkt und Boden unter sich hat, setzt auf (self.landed), auf jeder Höhe. Dann folgt er der Rampe
	über Treppen, Stufen und Hänge (wie der Santa-Schlitten, ChristmasRideController.track), und die Drachen laufen
	(DragonSleigh.follow). Gebremst wird nur vor einer echten Wand genau voraus, sonst gleitet er daran entlang. In Fahrt nach
	oben schauen oder die Taste hebt wieder ab. Von einer Terrasse gleitet er auf den Boden darunter; fehlt er ganz (Rand der
	Insel), schwebt er weiter statt zu fallen.

	Hindernisse (21.12.2026, Wunsch des Nutzers: überall hinkommen): kurze Strahlen von oben messen, wie hoch es unter dem
	Schlitten, unter den Drachen und in Flugrichtung ist. Er hebt sich von selbst darüber (fly.low Luft), wird davor nur so
	langsam wie nötig und sinkt danach wieder auf die gewählte Höhe.

	    local flight = DragonFlight.start(root, def, parent, phone)
	    flight:step(dt, moving, speed, { wish, ramp })     je Bild; speed = Tempo aus dem Fahr-System
	    DragonFlight.reach(params, base, dir, reach)       freier Weg am Boden über Stufen hinweg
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
--- So hohe Stufen fährt er am Boden hinauf (wie STEP im ChristmasRideController), alles darüber ist eine Wand
local STEP = 3.6
--- Wand-Fühler des Schlittens: X = seitlich, Y = über STEP (Mitte, beide Seiten, Kopfhöhe des Reiters)
local PROBES = { Vector2.new(0, 0.2), Vector2.new(-1.7, 0.2), Vector2.new(1.7, 0.2), Vector2.new(0, 2.1) }
--- Landen (22.12.2026: auf jeder Höhe): spots = Messpunkte unter dem Schlitten, even = so uneben darf es sein (Treppe geht),
--- near = erst so nah über der Schwebehöhe suchen, free = so viel Platz nach vorne, drop = so tiefe Kanten gleitet er hinunter
local LAND = { from = -2, spots = { 0, 3, -2.4 }, even = 4.2, near = 9, free = 9, drop = 16 }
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
	local solid = RaycastParams.new()
	solid.FilterType = Enum.RaycastFilterType.Exclude
	solid.RespectCanCollide = true
	local self = setmetatable({
		root = root, fly = fly, attachment = attachment, mover = mover, context = context, actions = actions,
		veil = RideVeil.new(parent, phone), flat = Vector3.zero, height = fly.start, rise = 0, time = 0,
		humanoid = root.Parent:FindFirstChildOfClass("Humanoid"),
		params = params, solid = solid, landed = false, settled = false, land = nil, parent = parent, skip = {}, nextLook = 0, nextFilter = 0, floor = 0, limit = math.huge, push = Vector3.zero,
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

--- Wohin schaut die Kamera? 1 = deutlich nach oben, -1 = deutlich nach unten, 0 = normale Sicht
function DragonFlight:sight()
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable then
		return 0
	end
	local S = self.fly.sight
	local pitch = math.deg(math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)))
	return math.clamp((pitch - S.up[1]) / (S.up[2] - S.up[1]), 0, 1) - math.clamp((pitch - S.down[1]) / (S.down[2] - S.down[1]), 0, 1)
end

--- Figuren und Begleiter wechseln, darum die Ausnahmen jede Sekunde neu
function DragonFlight:filter(now)
	if now < self.nextFilter then
		return
	end
	self.nextFilter = now + 1
	local list = { self.parent }
	for _, player in Players:GetPlayers() do
		table.insert(list, player.Character)
	end
	for _, name in LOOSE do
		table.insert(list, Workspace:FindFirstChild(name))
	end
	self.solid.FilterDescendantsInstances = list
	self.loose = table.clone(list)
	if #self.skip > 300 then
		self.skip = {}
	end
	table.move(self.skip, 1, #self.skip, #list + 1, list)
	self.params.FilterDescendantsInstances = list
end

--- So weit ist der Weg am Boden frei (Studs, höchstens reach): läuft in kleinen Schritten über Stufen, Rampen und Kanten.
--- Nur was höher als STEP ist, gilt als Wand. base = Boden-Punkt, dir waagrecht. Ein Abgrund ist kein Hindernis.
function DragonFlight.reach(params, base, dir, reach)
	local y, at = base.Y, 0
	while at < reach do
		local size = math.min(1.5, reach - at)
		local hit = Workspace:Raycast(Vector3.new(base.X + dir.X * at, y + STEP + 0.15, base.Z + dir.Z * at), dir * size, params)
		if hit and math.abs(hit.Normal.Y) < 0.6 then
			return at + hit.Distance, hit.Normal
		end
		at += size
		local floor = Workspace:Raycast(Vector3.new(base.X + dir.X * at, y + STEP + 0.1, base.Z + dir.Z * at), Vector3.new(0, -STEP - 20, 0), params)
		if floor == nil or floor.Position.Y < y - STEP then
			-- schmale Fuge zwischen zwei Stufen? Dann geht es dahinter auf gleicher Höhe weiter
			local beyond = Workspace:Raycast(Vector3.new(base.X + dir.X * (at + 0.8), y + STEP + 0.1, base.Z + dir.Z * (at + 0.8)), Vector3.new(0, -2 * STEP, 0), params)
			floor = beyond or floor
		end
		if floor == nil then
			return math.huge
		end
		y = floor.Position.Y
	end
	return math.huge
end

--- Freier Weg vor dem Gespann. Es zählt die bessere von Fahrt- und Wunschrichtung: wer schon wegdreht, bremst nicht.
--- self.limit = Tempo, mit dem er vor einer echten Wand noch anhält
--- self.along = drückt man schräg gegen eine nahe Wand, lenkt er daran entlang statt stehen zu bleiben (Richtung, sonst nil)
function DragonFlight:way(base, forward, wish)
	local free, wall = DragonFlight.reach(self.solid, base, forward, 26)
	self.along = nil
	if wish and wish.Magnitude > 0.1 then
		local goal = wish.Unit
		local room, normal = free, wall
		if goal:Dot(forward) < 0.995 then
			room, normal = DragonFlight.reach(self.solid, base, goal, 26)
		end
		if normal and room < 12 then
			local n = Vector3.new(normal.X, 0, normal.Z).Unit
			local into = -goal:Dot(n)
			if into > 0.15 and into < 0.92 then
				goal = (goal + n * into).Unit
				self.along = goal
				room = DragonFlight.reach(self.solid, base, goal, 26)
			end
		end
		local turn = goal:Dot(forward)
		if turn < 0.97 and turn > -0.3 then -- beim Wenden dreht er zuerst
			free = math.max(free, room)
		end
	end
	self.limit = if free < 26 then math.max((free - 10) * 3.2, 0) else math.huge
end

--- Im Sinkflug: Boden unter dem Schlitten, auf dem er stehen kann (überall, auch auf Terrassen, Treppen und Brücken).
--- self.land = Höhe über dem Platz, nil = hier nicht landen
function DragonFlight:ground(area, feet, forward)
	self.land = nil
	local position = self.root.Position
	local base = Vector3.new(position.X, area.origin.Y + feet, position.Z)
	local low, high = math.huge, -math.huge
	for _, ahead in LAND.spots do
		local hit = Workspace:Raycast(base + forward * ahead + Vector3.new(0, 4, 0), Vector3.new(0, -10 - self.fly.low - LAND.near, 0), self.solid)
		if hit == nil or hit.Normal.Y < 0.6 then
			return
		end
		local y = hit.Position.Y - area.origin.Y
		if y < LAND.from or (y > 4 and hit.Instance.Transparency >= 0.9 and not hit.Instance:IsA("Terrain")) then
			return -- unsichtbare Sperren sind kein Landeplatz
		end
		low, high = math.min(low, y), math.max(high, y)
	end
	if high - low > LAND.even or feet - high > self.fly.low + LAND.near then
		return
	end
	if DragonFlight.reach(self.solid, Vector3.new(position.X, area.origin.Y + high, position.Z), forward, LAND.free) < LAND.free then
		return -- steht mit der Nase vor einer Wand
	end
	self.land = high
end

--- Der Schlitten selbst fährt nie in eine Wand: was hineinzeigt, wird weggenommen, er gleitet daran entlang.
function DragonFlight:slide(velocity, floorY, look, tilt)
	for _ = 1, 2 do
		local speed = velocity.Magnitude
		if speed < 0.5 then
			break
		end
		local dir = velocity.Unit
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local ray = (dir + Vector3.new(0, tilt * dir:Dot(look), 0)) * (4.5 + speed * 0.08)
		for _, spot in PROBES do
			local base = Vector3.new(self.root.Position.X, floorY + STEP + spot.Y, self.root.Position.Z) + right * spot.X
			local hit = Workspace:Raycast(base, ray, self.solid)
			if hit and math.abs(hit.Normal.Y) < 0.6 then
				local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
				local gap = (base - hit.Position):Dot(n)
				local toward, allowed = -velocity:Dot(n), math.max((gap - 2.6) * 8, 0)
				if toward > allowed then
					velocity += n * (toward - allowed)
				end
			end
		end
	end
	return velocity
end

--- Steht er zu nah an einer Wand (von einer Kante heruntergeglitten, eng gewendet), schiebt ihn das sanft weg. self.push = Tempo
function DragonFlight:clear(floorY, look)
	local base = Vector3.new(self.root.Position.X, floorY + STEP + 0.2, self.root.Position.Z)
	local right = Vector3.new(-look.Z, 0, look.X)
	local push = Vector3.zero
	for _, dir in { look, -look, right, -right } do
		local hit = Workspace:Raycast(base, dir * 2.5, self.solid)
		if hit and math.abs(hit.Normal.Y) < 0.6 then
			push += Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit * (2.5 - hit.Distance) * 5
		end
	end
	self.push = push
end

--- Von welcher Höhe aus die Rampe unter dem gelandeten Schlitten gemessen wird (Welt-Höhe), nil = er fliegt
function DragonFlight:rampFrom(feetY)
	if not self.landed then
		return nil
	end
	return if self.settled or self.landY == nil then feetY else self.landY
end

--- Hindernisse messen: self.floor = so hoch muss er mindestens (ohne Luft), self.limit = höchstens so schnell
function DragonFlight:look(area, feet, forward, moving)
	local position = self.root.Position
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local floor, limit = 0, math.huge
	for _, spot in UNDER do
		local at = position + forward * spot[1] + right * spot[2]
		floor = math.max(floor, self:top(area, at.X, at.Z))
	end
	if floor + self.fly.low - feet > 3 and floor > feet + 1 then
		limit = 6 -- steht schon vor etwas Hohem: erst steigen
	end
	if moving then
		for _, distance in AHEAD do
			local at = position + forward * distance
			local top = self:top(area, at.X, at.Z)
			local need = top + self.fly.low - feet
			if need > 0 then
				floor = math.max(floor, top)
				if top > feet + 1 then -- beim Abheben vom Boden nicht bremsen
					limit = math.min(limit, math.max(self.fly.auto * 0.85 * (distance - 14) / need, 6))
				end
			end
		end
	end
	self.floor, self.limit = floor, limit
end

--- info = { wish = Wunschrichtung, ramp = Rampe unter dem Schlitten (ChristmasRideController.track, nur gelandet) }
function DragonFlight:step(dt, moving, speed, info)
	local root, fly = self.root, self.fly
	dt = math.min(dt, 0.1)
	self.time += dt
	local position = root.Position
	local area = Bounds.areaAt(position)
	-- vorwärts, wohin die Drachen schauen; ohne Eingabe langsam ausgleiten
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	-- Steigen und Sinken: Blick (nur in Fahrt, im Stand schaut man sich frei um), Tasten, Knöpfe
	local press = touch
	if UserInputService:GetFocusedTextBox() == nil then
		press += (if self.actions.Up:GetState() then 1 else 0) - (if self.actions.Down:GetState() then 1 else 0)
	end
	press = math.clamp(press + (if moving then self:sight() else 0), -1, 1)
	local feet, tilt, rate = 0, 0, 0
	if area then
		feet = position.Y - self.humanoid.HipHeight - root.Size.Y / 2 - area.origin.Y
		self:filter(self.time)
		local ramp = info.ramp
		if self.landed then
			if ramp.goal then
				self.land, tilt, rate = ramp.h - area.origin.Y, ramp.tilt, ramp.rate
			else
				-- Kante: liegt darunter wieder Boden, gleitet er dorthin hinunter, sonst schwebt er weiter
				local hit = Workspace:Raycast(position - Vector3.new(0, position.Y - area.origin.Y - feet - 2, 0), Vector3.new(0, -2 - LAND.drop, 0), self.solid)
				self.land = if hit and hit.Normal.Y > 0.6 then hit.Position.Y - area.origin.Y else nil
				self.settled = false
			end
			-- abheben nur, wenn darüber frei ist
			if self.land == nil or (press > 0.15 and Workspace:Raycast(position, Vector3.new(0, 12, 0), self.solid) == nil) then
				self.landed, self.settled, self.land = false, false, nil
				self.height = math.max(feet, fly.low)
				self.nextLook = 0
			end
		end
		if self.time >= self.nextLook then
			self.nextLook = self.time + 0.07
			if not self.landed then
				self.land = nil
				if press < -0.1 then
					self:ground(area, feet, look)
				end
				if self.land and feet - self.land < fly.low + 1.5 then
					self.landed, self.settled = true, false
				end
			end
			if self.land then
				if moving then
					local from = math.max(self.land, if self.landed then -math.huge else feet - fly.low)
					self:way(Vector3.new(position.X, area.origin.Y + from, position.Z), look, info.wish)
				else
					self.limit, self.along = math.huge, nil
				end
				if self.landed then
					self:clear(area.origin.Y + math.max(self.land, feet), look)
				end
			else
				self.along = nil
				self:look(area, feet, look, moving)
			end
		end
		self.landY = self.land and self.land + area.origin.Y
	end
	local pace = math.min(speed, self.limit)
	if self.landed then
		-- am Hang ist der Weg länger als von oben gesehen
		pace *= math.max(1 / math.sqrt(1 + tilt * tilt), 0.72)
	end
	local wish = if moving then look * pace else Vector3.zero
	-- am Boden folgt er der Lenkung direkt, in der Luft schwingt er weich nach
	self.flat = self.flat:Lerp(wish, 1 - math.exp(-(if self.landed then (if moving then 14 else 5) elseif moving then 4.5 else 2.2) * dt))
	if area then
		self.flat = Bounds.steer(area, position, self.flat)
		if self.landed then
			self.flat = self:slide(self.flat, area.origin.Y + math.max(self.land, feet), look, tilt)
		end
	end
	-- Höhe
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
		local soft = 9
		if self.landed then
			-- aufsetzen, danach der Rampe über die Stufen dicht folgen
			self.height = fly.low
			local off = self.land - feet
			self.settled = math.abs(off) < (if self.settled then 2.5 else 0.5)
			if self.settled then
				vertical, soft = math.clamp(rate + off * 12, -65, 65), 45
			else
				vertical = rate + math.clamp(off * 3.2, -fly.climb * 1.2, fly.climb * 1.3)
			end
		else
			-- über freiem Boden sinken: nur er zählt, vor Hindernissen bremst er (way)
			local over = (self.land or self.floor) + fly.low
			local goal = math.min(math.max(self.height, over), fly.high) + math.sin(self.time * 1.7) * 0.35
			vertical = math.clamp((goal - feet) * 3.2, -fly.climb * 1.2, if over > self.height then fly.auto else fly.climb * 1.3)
		end
		-- weich an- und abschwellen
		self.lift = (self.lift or 0) + (vertical - (self.lift or 0)) * (1 - math.exp(-soft * dt))
		vertical = self.lift
	end
	local push = if self.landed then self.push else Vector3.zero
	self.mover.VectorVelocity = Vector3.new(self.flat.X + push.X, vertical, self.flat.Z + push.Z)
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
