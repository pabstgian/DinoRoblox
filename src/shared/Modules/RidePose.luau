--!nonstrict
--[[
	RidePose – Haltung des Reiters auf den Weihnachts-Gefährten (21.12.2026, Wunsch des Nutzers: an den Zügeln festhalten,
	Körper bewegt sich mit). Nur Client, für jeden sichtbaren Reiter. Liegt über der Sitz-Animation: jedes Bild werden die
	Gelenke (Transform) nach dem Animator gesetzt, darum nur in RunService.PreSimulation aufrufen.

	R15 mit AnimationConstraint (Avatar Joint Upgrade) oder Motor6D und R6. Es wird nichts an C0/C1 geändert.

	    local pose = RidePose.new(character, humanoid, root, reins)   reins = true: Hände an die Zügel (Rentier)
	    pose:step(dt, { bob, pitch, roll, steer, speed })
	        bob = Auf und Ab des Sattels (Studs), pitch / roll = Neigung des Gefährts (rad), steer = Kurve (rad, + = links)
	    pose.hands[-1 | 1]      Attachment in der linken / rechten Hand (für die Leinen), nil ohne Zügel
	    pose:release()
]]

local RidePose = {}
RidePose.__index = RidePose

local V, A = Vector3.new, CFrame.Angles

--- Griff vor dem Bauch, von der Mitte des HumanoidRootPart aus (Studs)
local GRIP = V(0.4, -0.12, -1.32)
local NAMES = {
	R15 = { hip = "Root", waist = "Waist", neck = "Neck", thigh = { "LeftHip", "RightHip" }, shoulder = { "LeftShoulder", "RightShoulder" },
		elbow = { "LeftElbow", "RightElbow" }, wrist = { "LeftWrist", "RightWrist" }, hand = { "LeftHand", "RightHand" } },
	R6 = { hip = "RootJoint", neck = "Neck", thigh = { "Left Hip", "Right Hip" }, shoulder = { "Left Shoulder", "Right Shoulder" },
		hand = { "Left Arm", "Right Arm" } },
}

function RidePose.new(character, humanoid, root, reins)
	local r6 = humanoid.RigType == Enum.HumanoidRigType.R6
	local self = setmetatable({
		root = root, r6 = r6, reins = reins, names = if r6 then NAMES.R6 else NAMES.R15, joints = {}, hands = {}, grips = {},
		weight = 0, phase = 0, follow = 0, steer = 0, roll = 0, pitch = 0,
	}, RidePose)
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			for _, j in part:GetChildren() do
				if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
					self.joints[j.Name] = { joint = j, c0 = j.Attachment0.CFrame, c1 = j.Attachment1.CFrame, base = j.Transform }
				elseif j:IsA("Motor6D") then
					self.joints[j.Name] = { joint = j, c0 = j.C0, c1 = j.C1, base = j.Transform }
				end
			end
		end
	end
	if reins then
		for i, side in { -1, 1 } do
			local hand = character:FindFirstChild(self.names.hand[i])
			if hand then
				local spot = Instance.new("Attachment")
				spot.Name = "XmasRein"
				spot.Position = if r6 then V(0, -0.85, 0) else V(0, -hand.Size.Y * 0.15, 0)
				spot.Parent = hand
				self.hands[side] = spot
				self.grips[side] = spot.Position
			end
		end
	end
	return self
end

--- Gelenk holen. Hat der Animator seit dem letzten Bild nicht geschrieben (gedrosselt), gilt seine letzte Pose weiter.
local function entry(self, name)
	local e = name and self.joints[name]
	if e == nil or e.joint.Parent == nil then
		return nil
	end
	local now = e.joint.Transform
	if now ~= e.written then
		e.base = now
	end
	return e
end

local function write(e, transform)
	e.joint.Transform = transform
	e.written = e.joint.Transform
end

--- Zusätzliche Drehung in den Achsen des Körperteils davor
local function offset(e, extra)
	local turn = e.c0.Rotation
	return turn:Inverse() * extra * turn * e.base
end

local function child(parent, e, transform)
	return parent * e.c0 * transform * e.c1:Inverse()
end

--- Achsenkreuz: Y entlang y, X so nah wie möglich an hint
local function frame(y, hint)
	y = y.Unit
	local x = hint - y * hint:Dot(y)
	x = if x.Magnitude > 1e-3 then x.Unit else y:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y)
end

--- Arm so stellen, dass die Hand am Griff ist (Schulter und Ellbogen, Ellbogen nach unten aussen)
local function reach(self, i, side, torso, goal, weight)
	local names = self.names
	local shoulder = entry(self, names.shoulder[i])
	local grip = self.grips[side]
	if shoulder == nil or grip == nil then
		return
	end
	local from = (torso * shoulder.c0).Position
	local to = goal - from
	if self.r6 then
		local arm = CFrame.new(from) * frame(to, torso.RightVector) * frame(grip - shoulder.c1.Position, Vector3.xAxis):Inverse() * CFrame.new(-shoulder.c1.Position)
		write(shoulder, shoulder.base:Lerp((torso * shoulder.c0):Inverse() * arm * shoulder.c1, weight))
		return
	end
	local elbow, wrist = entry(self, names.elbow[i]), entry(self, names.wrist[i])
	if elbow == nil or wrist == nil then
		return
	end
	local upper = elbow.c0.Position - shoulder.c1.Position
	local lower = (wrist.c0 * wrist.c1:Inverse()) * grip - elbow.c1.Position
	local a, b = upper.Magnitude, lower.Magnitude
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.985)
	local line = to.Unit
	local along = (a * a - b * b + d * d) / (2 * d)
	local out = math.sqrt(math.max(a * a - along * along, 0))
	local pole = torso:VectorToWorldSpace(V(side * 0.5, -1, 0.3))
	pole = (pole - line * pole:Dot(line)).Unit
	local bend = from + line * along + pole * out
	local first, second = bend - from, from + line * d - bend
	local hinge = first:Cross(second)
	hinge = if hinge.Magnitude > 1e-3 then hinge.Unit else torso.RightVector
	local upperCf = CFrame.new(from) * frame(first, hinge) * frame(upper, Vector3.xAxis):Inverse() * CFrame.new(-shoulder.c1.Position)
	local lowerCf = CFrame.new(bend) * frame(second, hinge) * frame(lower, Vector3.xAxis):Inverse() * CFrame.new(-elbow.c1.Position)
	write(shoulder, shoulder.base:Lerp((torso * shoulder.c0):Inverse() * upperCf * shoulder.c1, weight))
	write(elbow, elbow.base:Lerp((upperCf * elbow.c0):Inverse() * lowerCf * elbow.c1, weight))
	write(wrist, wrist.base:Lerp(CFrame.identity, weight))
end

function RidePose:step(dt, info)
	self.weight = math.min(self.weight + dt / 0.3, 1)
	local w = self.weight * self.weight * (3 - 2 * self.weight)
	local names, reins = self.names, self.reins
	local soft = 1 - math.exp(-9 * dt)
	self.steer += (info.steer - self.steer) * soft
	self.roll += (info.roll - self.roll) * soft
	self.pitch += (info.pitch - self.pitch) * soft
	self.follow += (info.bob - self.follow) * soft
	local steer, roll, pitch = self.steer, self.roll, self.pitch
	local pace = math.clamp(info.speed / 34, 0, 1)
	self.phase += dt * (1.6 + 7.4 * pace)
	local swing, nod = math.sin(self.phase), math.sin(self.phase * 2)

	-- Hüfte geht mit dem Sattel mit
	local hip = entry(self, names.hip)
	if hip == nil then
		return
	end
	local lean = if reins then 0.05 + 0.2 * pace else 0
	local sway = if reins then 0.02 + 0.03 * pace else 0
	local inHip = if self.r6 then lean * 0.5 else 0
	local hipT = offset(hip, CFrame.new(0, info.bob * 0.85 * w, 0) * A((pitch - inHip) * w, 0, (roll + swing * sway) * w))
	write(hip, hipT)
	local torso = child(self.root.CFrame, hip, hipT)
	-- Oberkörper: nach vorne lehnen, federn, in die Kurve legen
	local waist = entry(self, names.waist)
	if waist then
		local spring = math.clamp((info.bob - self.follow) * 0.8, -0.12, 0.12)
		local waistT = offset(waist, A((-lean + spring + nod * sway - pitch * 0.5) * w, (steer * 0.3 + swing * sway) * w, (roll * 0.5 - swing * sway * 1.4) * w))
		write(waist, waistT)
		torso = child(torso, waist, waistT)
	end
	-- Kopf bleibt ruhig und schaut in die Kurve
	local neck = entry(self, names.neck)
	if neck then
		write(neck, offset(neck, A((lean * 0.8 - nod * sway - pitch * 0.4) * w, steer * 0.55 * w, -roll * 0.8 * w)))
	end
	if not reins then
		return
	end
	for i, side in { -1, 1 } do
		-- Beine aussen am Sattel, Fersen etwas nach hinten
		local thigh = entry(self, names.thigh[i])
		if thigh then
			write(thigh, offset(thigh, A((-0.26 + nod * 0.03 * pace) * w, -side * 0.24 * w, 0)))
		end
		-- Hände: geben im Takt nach, die innere Hand zieht in der Kurve zurück
		local pull = -side * steer -- + = innere Hand
		local grip = V(side * (GRIP.X + math.max(pull, 0) * 0.35), GRIP.Y + info.bob * 0.8 + nod * 0.05 * pace, GRIP.Z - 0.12 * pace + pull * 0.5 + nod * 0.05 * pace)
		reach(self, i, side, torso, self.root.CFrame * grip, w)
	end
end

function RidePose:release()
	for _, e in self.joints do
		if e.written and e.joint.Parent and e.joint.Transform == e.written then
			e.joint.Transform = e.base
		end
	end
	for _, spot in self.hands do
		spot:Destroy()
	end
	self.hands, self.joints = {}, {}
end

return RidePose
