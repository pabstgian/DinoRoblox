--!strict
-- Sample the game's dinosaur clips directly. Every viewer, including a late joiner,
-- can seek to the same pose without replaying prior actions or running a second clock.
local library = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Animations")
local Rig = require(library:WaitForChild("Rig") :: ModuleScript)
local Clips = require(library:WaitForChild("Actions") :: ModuleScript)
local Gait = require(library:WaitForChild("Locomotion") :: ModuleScript)

local Action = {}

type Frame = {
	phase: string,
	index: number,
	round: number,
	elapsed: number,
	duration: number,
	attacker: number,
	impact: number,
	heavy: boolean,
	ko: boolean,
	time: number?,
	contactY: number?,
}

local function ramp(x: number, a: number, b: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Pick a stance per exchange, independently of render rate or join time.
-- Its windup unwinds before the authored contact marker.
local function windup(s: Rig.State, frame: Frame, style: number)
	local u = frame.elapsed / frame.impact
	local load = ramp(u, 0, 0.5) * (1 - ramp(u, 0.5, 1))
	if style == 0 then
		-- Drive up from a low crouch.
		Rig.move(s, "Body", load, 0, -0.1 * s.hipH, 0)
		Rig.rot(s, "LegLowerL", load, -0.25, 0, 0)
		Rig.rot(s, "LegLowerR", load, -0.25, 0, 0)
		Rig.chain(s, s.neck, load, -0.14, 0, 0)
	elseif style == 1 then
		-- Raise the jaws for a downward bite.
		Rig.chain(s, s.neck, load, 0.22, 0, 0)
		Rig.rot(s, "Head", load, 0.13, 0, 0)
		Rig.rot(s, "Jaw", load, -0.2, 0, 0)
		Rig.chain(s, s.tail, load, -0.19, 0, 0)
	else
		-- Roll one shoulder back, counterbalancing with the tail.
		local turn = load * (if style == 2 then -1 else 1)
		Rig.rot(s, "Body", turn, 0, 0.1, 0.075)
		Rig.chain(s, s.neck, turn, 0, 0.21, 0)
		Rig.chain(s, s.tail, turn, 0, -0.38, 0)
	end
end

local function attack(s: Rig.State, frame: Frame, clips: {[string]: any}, headY: number, floorY: number)
	local t = frame.elapsed - frame.impact
	local heavy = frame.heavy or frame.ko
	local style = (math.floor((frame.index - 3) / 2) + frame.round + frame.attacker) % 4
	local super = frame.ko or (heavy and style == 1)
	local clip = if super then clips.Super elseif heavy then clips.Special else clips.Attack
	local stop = if heavy then 0.08 else 0.042
	local recover = math.min(frame.duration - frame.impact - stop, if heavy then 0.93 else 0.76)
	local progress = math.clamp((t - stop) / recover, 0, 1)
	local sample = if t < 0 then clip.impact * frame.elapsed / frame.impact
		else clip.impact + (clip.length - clip.impact) * progress
	local weight = 1 - ramp(progress, 0.87, 1)
	if super then
		Clips.super(s, clip, sample, weight)
	elseif heavy then
		Clips.special(s, clip, sample, weight)
	else
		Clips.attack(s, clip, sample, weight)
	end
	if t < 0 then windup(s, frame, style) end

	-- Normalize the reach of long and short species to the gap between snouts.
	-- Recipes already animate the torso, so blend its translation into the drive.
	local launch = if heavy then -0.29 else -0.2
	local drive = ramp(t, launch, 0) * (1 - ramp(progress, 0.12, 0.97))
	local body = s.joints.Body
	if body then
		local reach = (if heavy then 17 else 14) / s.scale
		body.tz = math.clamp(body.tz, -reach, reach * 0.45) * (1 - drive) - drive * reach
	end
	if frame.contactY then
		local tilt = math.clamp((frame.contactY - floorY - headY) / (s.length * s.scale * 0.45), -0.37, 0.33)
		Rig.chain(s, s.neck, drive, tilt, 0, 0)
		Rig.rot(s, "Head", drive, tilt * 0.4, 0, 0)
	end
end

function Action.new(model: Model, side: number, center: Vector3, right: Vector3)
	local s = assert(Rig.build(model), "Live fighter requires an animated dinosaur")
	local length, height = s.scale * s.length, s.scale * s.height
	local outward = right * side
	local home = CFrame.lookAt(center + outward * (length / 2 + 6), center)
	local approach = math.clamp(182 - length, 0, 58)
	local fall = math.min(22, length * 0.22)
	local head = s.joints.Head
	local headY = height * 0.64
	if head and head.motor.Part0 then
		local joint = head.motor.Part0.CFrame * head.motor.C0
		headY = math.clamp(model:GetPivot():PointToObjectSpace(joint.Position).Y, height * 0.38, height * 0.82)
	end
	local clips: { [string]: any } = {}
	for _, name in { "Attack", "Special", "Super", "Hit", "KO", "Roar", "Victory" } do
		local clip: any = Clips.timing(name, s)
		clip.side = side
		clips[name] = clip
	end
	local fighter = { length = length, height = height }
	s.seed = if side < 0 then 1.8 else 5.2

	function fighter:contact(): Vector3
		return center + outward * 7 + Vector3.yAxis * headY
	end

	-- Called in PreSimulation after Animator has reset the motor transforms.
	function fighter:step(frame: Frame)
		local t, phase = frame.elapsed, frame.phase
		local active = side == frame.attacker
		local offset = 0
		local idle = 0.35
		s.time = (frame.time or t) + s.seed
		s.flapPhase = s.time * s.P.wingIdleHz * s.tempo * math.pi * 2
		s.walkW = 0
		Rig.clear(s)

		if phase == "Intro" then
			offset = approach
			local delay = if side < 0 then 0 else 0.45
			local sample = clips.Roar.length * math.max(t - delay, 0) / (frame.duration - delay)
			Clips.roar(s, clips.Roar, sample, 1)
		elseif phase == "Run" then
			-- Trapezoidal speed profile, with gait phase integrated over distance.
			local u = math.clamp(t / frame.duration, 0, 1)
			local edge = 0.18
			local x = if u < edge then u * u / (2 * edge)
				elseif u > 1 - edge then 1 - edge - (1 - u)^2 / (2 * edge)
				else u - edge / 2
			local travel = x / (1 - edge)
			offset = approach * (1 - travel)
			s.moveSpeed = approach / (frame.duration * (1 - edge))
			local rate, amp = Gait.stepRate(s)
			-- 21.12.2026 (Wunsch des Nutzers: Schritte beim Heranlaufen zu langsam): für die Riesen-Modelle ergab der
			-- Takt nur 0,35 bis 0,6 Schrittpaare pro Sekunde mit halber Bewegung. Jetzt 1,7 bis 2,4 mit voller.
			rate = math.clamp(rate * 3.6, 1.7, 2.4)
			amp = math.max(amp, 1)
			s.walkPhase = rate * frame.duration * x * 2 * math.pi + (if side > 0 then math.pi else 0)
			s.walkAmp = amp
			s.walkW = ramp(u, 0, edge) * (1 - ramp(u, 1 - edge, 1))
			Gait.walk(s, nil, t, s.walkW)
			idle *= 1 - s.walkW
		elseif phase == "Strike" then
			local hit = t - frame.impact
			if active then
				attack(s, frame, clips, headY, center.Y)
			elseif hit < 0 then
				-- Sink into the stance just before the attacker connects.
				local brace = ramp(hit, -0.38, -0.07) * (1 - ramp(hit, -0.07, 0))
				Rig.move(s, "Body", brace, 0, -0.045 * s.hipH, 0)
				Rig.rot(s, "Head", brace, -0.1, 0, 0)
			elseif frame.ko then
				local p = math.clamp(hit / 0.45, 0, 1)
				offset = fall * (1 - (1 - p)^3)
				Clips.ko(s, clips.KO, hit * clips.KO.length / (frame.duration - frame.impact), 1)
				Clips.hit(s, clips.Hit, math.min(hit, clips.Hit.length), 1 - ramp(hit, 0.08, 0.32))
				idle *= 1 - ramp(hit, 0, 0.2)
			else
				local knock = if frame.heavy then 11 else 6
				local p = math.clamp(hit / 0.24, 0, 1)
				offset = knock * (1 - (1 - p)^3) * (1 - ramp(hit, 0.33, frame.duration - frame.impact - 0.08))
				Clips.hit(s, clips.Hit, math.min(hit, clips.Hit.length), if frame.heavy then 1.18 else 1)
			end
		elseif phase == "Victory" then
			if active then
				Clips.victory(s, clips.Victory, t, 1)
			else
				offset = fall
				Clips.ko(s, clips.KO, clips.KO.length, 1)
				idle = 0
			end
		end
		if idle > 0 then
			Gait.idle(s, nil, s.time, idle)
		end
		model:PivotTo(home * CFrame.new(0, 0, offset))
		Rig.apply(s)
	end

	function fighter:destroy()
		Rig.reset(s)
	end

	return fighter
end

return Action
