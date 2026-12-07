--!strict
--[[
	Animations/Locomotion – Idle (Stehen) und Walk (Laufen/Fliegen/Schwimmen) je Gangart.

	Gangarten und ihre Parameter: Profiles.luau. Beide Clips sind Schleifen und addieren mit Gewicht w.
	Die Schrittfrequenz folgt der Laufgeschwindigkeit (Animations.setMoveSpeed, Studs/s); ohne Angabe gilt
	stepHz × Tempo (grosse Tiere langsamer).
]]

local Rig = require(script.Parent.Rig)

type State = Rig.State

local rot = Rig.rot
local move = Rig.move
local chain = Rig.chain
local wave = Rig.wave
local limb = Rig.limb

local sin, cos, abs, max = math.sin, math.cos, math.abs, math.max
local PI = math.pi
local TWO_PI = PI * 2

local Locomotion = {}

-- Namen-Sätze für legPair: { obenL, obenR, untenL, untenR, FussL, FussR }
local HIND = { "LegUpperL", "LegUpperR", "LegLowerL", "LegLowerR", "FootL", "FootR" }
local FRONT = { "FrontUpperL", "FrontUpperR", "FrontLowerL", "FrontLowerR", "FrontFootL", "FrontFootR" }
local ARMS_AS_LEGS = { "ArmUpperL", "ArmUpperR", "ArmLowerL", "ArmLowerR", "HandL", "HandR" }
local FLIP_FRONT = { "FlipperFrontL", "FlipperFrontR", "", "", "", "" }
local FLIP_BACK = { "FlipperBackL", "FlipperBackR", "", "", "", "" }

local BY_LENGTH: { [string]: boolean } = { fly = true, swim = true, slither = true }

-------------------------------------------------------------------------------- Takt
local function cycleLength(s: State): number
	local base = if BY_LENGTH[s.gait] then s.length else s.hipH
	return max(base * s.scale * s.P.strideK, 0.3)
end

--- Schrittfrequenz (Hz) und Amplituden-Faktor (langsam = kleinere Schritte).
function Locomotion.stepRate(s: State): (number, number)
	local P = s.P
	local nominal = P.stepHz * s.tempo
	local speed = s.moveSpeed
	if speed == nil then
		return nominal, 1
	end
	local hz = speed / cycleLength(s)
	local amp = math.clamp(hz / max(nominal, 1e-3), 0.5, 1.2)
	return math.clamp(hz, P.minStepHz, P.maxStepHz), amp
end

--- Phasen weiterschalten (einmal pro Takt, vor dem Auswerten).
function Locomotion.advance(s: State, dt: number)
	local P = s.P
	s.time += dt
	local hz, amp = Locomotion.stepRate(s)
	s.walkAmp = amp
	s.walkPhase = (s.walkPhase + dt * hz * TWO_PI) % TWO_PI
	local flapHz = (P.wingIdleHz + (P.wingHz - P.wingIdleHz) * s.walkW) * s.tempo
	s.flapPhase = (s.flapPhase + dt * flapHz * TWO_PI) % TWO_PI
end

-------------------------------------------------------------------------------- Bausteine
--- Ein Gliederpaar im Gegentakt. A = Schwung, K = Kniebeuge beim Vorschwingen,
--- kneeSign -1 = Ellbogen beugt nach vorn (Affenarm).
local function legPair(s: State, w: number, p: number, A: number, K: number, names: { string }, splay: number, kneeSign: number)
	local sn, cs = sin(p), cos(p)
	local thighL = A * sn
	local thighR = -A * sn
	local kneeL = -K * max(0, cs) * kneeSign
	local kneeR = -K * max(0, -cs) * kneeSign
	limb(s, names[1], w, thighL, K * 0.6 * max(0, cs), splay, -1)
	limb(s, names[2], w, thighR, K * 0.6 * max(0, -cs), splay, 1)
	rot(s, names[3], w, kneeL, 0, 0)
	rot(s, names[4], w, kneeR, 0, 0)
	local up = 1 - splay
	local comp = s.P.footComp
	rot(s, names[5], w, -(thighL * up + kneeL) * comp, 0, 0)
	rot(s, names[6], w, -(thighR * up + kneeR) * comp, 0, 0)
end

local function bodyWalk(s: State, w: number, p: number, amp: number)
	local P = s.P
	local sn, cs = sin(p), cos(p)
	move(s, "Body", w, 0, P.bob * s.hipH * amp * (abs(cs) - 0.64), 0)
	rot(s, "Body", w, P.pitch * amp * sin(2 * p) - P.lean, P.sway * amp * sn, -P.roll * amp * cs)
end

local function neckWalk(s: State, w: number, p: number, amp: number)
	local P = s.P
	local nod = sin(2 * p) * amp
	local yaw = P.sway * amp * sin(p) * 0.5
	-- Hals hebt beim Vorlehnen (lean) gegen, damit der Kopf nach vorn schaut
	chain(s, s.neck, w, -P.neckNod * nod + P.lean * 0.8, -yaw, 0)
	rot(s, "Head", w, P.headNod * nod * 0.6, -yaw, 0)
	if P.headBob > 0 then
		-- Vogel: Kopf ruckt vor und zurück
		move(s, "Head", w, 0, 0, -P.headBob * s.hipH * sin(2 * p))
	end
end

local function tailWalk(s: State, w: number, p: number, amp: number)
	local P = s.P
	wave(s, s.tail, w, 2, P.tailWag * amp, p + PI * 0.5, P.tailLag)
	chain(s, s.tail, w, P.tailLift * amp * sin(2 * p), 0, 0)
end

local function armsWalk(s: State, w: number, p: number, amp: number, upperL: string, upperR: string, lowerL: string, lowerR: string)
	local a = s.P.armSwing * amp * sin(p)
	rot(s, upperL, w, -a, 0, 0)
	rot(s, upperR, w, a, 0, 0)
	rot(s, lowerL, w, 0.5 * max(0, a), 0, 0)
	rot(s, lowerR, w, 0.5 * max(0, -a), 0, 0)
end

--- Flügelschlag um Z (beide Flügel gleichzeitig hoch bei amp*sin > 0), Spitze läuft nach.
local function flap(s: State, w: number, phase: number, amp: number)
	local f = amp * sin(phase)
	local tip = amp * 0.6 * sin(phase - 0.9)
	rot(s, "WingL", w, 0, 0, -f)
	rot(s, "WingR", w, 0, 0, f)
	rot(s, "WingTipL", w, 0, 0, -tip)
	rot(s, "WingTipR", w, 0, 0, tip)
end
Locomotion.flap = flap

--- Flossen. style "flipper": Unterwasser-Flug (alle vier schlagen, hinten versetzt, Anstellwinkel dreht mit);
--- sonst kleine Steuer-Bewegung.
local function flippers(s: State, w: number, phase: number, amp: number, style: string)
	if style == "flipper" then
		local f = amp * sin(phase)
		local b = amp * 0.85 * sin(phase - PI * 0.5)
		local tf = amp * 0.35 * cos(phase)
		local tb = amp * 0.3 * cos(phase - PI * 0.5)
		rot(s, "FlipperFrontL", w, tf, 0, -f)
		rot(s, "FlipperFrontR", w, tf, 0, f)
		rot(s, "FlipperBackL", w, tb, 0, -b)
		rot(s, "FlipperBackR", w, tb, 0, b)
	else
		local f = amp * 0.5 * sin(phase)
		rot(s, "FlipperFrontL", w, 0.3 * f, 0.2 * f, -f)
		rot(s, "FlipperFrontR", w, 0.3 * f, -0.2 * f, f)
		rot(s, "FlipperBackL", w, 0, 0, 0.6 * f)
		rot(s, "FlipperBackR", w, 0, 0, -0.6 * f)
	end
end
Locomotion.flippers = flippers

-------------------------------------------------------------------------------- Idle
function Locomotion.idle(s: State, _track: any, _t: number, w: number)
	local P = s.P
	local tt = s.time * s.tempo
	local sd = s.seed
	local breath = sin(tt * 1.7)
	local gait = s.gait

	-- Atmen und Gewicht verlagern
	move(s, "Body", w, 0, P.breathe * s.hipH * breath, 0)
	rot(s, "Body", w, 0.01 * breath, 0.015 * P.shift * sin(tt * 0.37 + sd), 0.012 * P.shift * sin(tt * 0.29 + sd * 1.3))

	-- Umschauen (zwei Sinus mit krummen Frequenzen = wirkt zufällig)
	local look = (sin(tt * 0.31 + sd) * 0.65 + sin(tt * 0.77 + sd * 2.1) * 0.35) * P.look
	local lift = (sin(tt * 0.23 + sd * 1.7) * 0.6 + sin(tt * 0.53 + sd) * 0.4) * P.neckIdle
	chain(s, s.neck, w, lift - P.neckIdle * 0.3 * breath, look * 0.45, 0)
	rot(s, "Head", w, -lift * 0.4 + 0.015 * breath, look * 0.55, look * 0.12)
	-- Kiefer: leicht hecheln (Ruhepose ist offen)
	rot(s, "Jaw", w, -P.jawIdle * (0.5 + 0.5 * sin(tt * 1.7 + 0.6)), 0, 0)

	-- Schwanz pendelt langsam
	wave(s, s.tail, w, 2, P.tailWagIdle, tt * 1.1 + sd, P.tailLag)

	-- Arme (bzw. Ärmchen an Front-Gelenken)
	local arm = sin(tt * 1.7 + 0.8) * P.armIdle
	rot(s, "ArmUpperL", w, arm, 0, 0)
	rot(s, "ArmUpperR", w, arm * 0.8, 0, 0)
	rot(s, "ArmLowerL", w, arm * 0.6, 0, 0)
	rot(s, "ArmLowerR", w, arm * 0.5, 0, 0)
	if P.frontAsArms then
		rot(s, "FrontUpperL", w, arm, 0, 0)
		rot(s, "FrontUpperR", w, arm * 0.8, 0, 0)
	end

	-- Flügel: nur Flieger mit ausgebreiteten Flügeln schlagen im Stand (Schweben).
	-- Gefaltete Flügel (Hände am Boden, z.B. Quetzalcoatlus) bleiben ruhig.
	if s.hasWings and gait ~= "wingWalk" then
		if gait == "fly" and not s.wingsDown and P.wingFlapIdle > 0 then
			flap(s, w, s.flapPhase, P.wingFlapIdle)
		elseif s.wingsDown and P.wingFlapIdle > 0 then
			-- gefaltete Vogelflügel: kurz lüften
			local ruffle = P.wingFlapIdle * max(0, sin(tt * 0.9 + sd)) ^ 4
			rot(s, "WingL", w, 0, 0, -ruffle)
			rot(s, "WingR", w, 0, 0, ruffle)
		end
	end

	if gait == "swim" then
		-- im Stand langsam weiter paddeln
		flippers(s, w, tt * 1.2 + sd, P.flipperAmp * 0.4, P.swimStyle)
		if P.swimStyle == "whale" then
			wave(s, s.tail, w, 1, P.tailWagIdle * 0.6, tt * 1.0, P.tailLag)
		end
	elseif gait == "slither" then
		wave(s, s.bodyChain, w, 2, P.undulate * 0.2, tt * 0.8 + sd, P.tailLag)
		-- Kobra-artiges Wiegen des erhobenen Halses
		chain(s, s.neck, w, 0, 0.12 * sin(tt * 0.9 + sd), 0)
		rot(s, "Head", w, 0, -0.08 * sin(tt * 0.9 + sd), 0)
	elseif gait == "flipperWalk" then
		flippers(s, w, tt * 1.1 + sd, P.flipperAmp * 0.25, "tail")
	end
end

-------------------------------------------------------------------------------- Walk je Gangart
local WALKS: { [string]: (State, number) -> () } = {}

WALKS.biped = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	legPair(s, w, p, P.hindSwing * amp, P.hindKnee * amp, HIND, s.splayHind, 1)
	if P.frontAsArms then
		armsWalk(s, w, p, amp, "FrontUpperL", "FrontUpperR", "FrontLowerL", "FrontLowerR")
	else
		armsWalk(s, w, p, amp, "ArmUpperL", "ArmUpperR", "ArmLowerL", "ArmLowerR")
	end
	bodyWalk(s, w, p, amp)
	neckWalk(s, w, p, amp)
	tailWalk(s, w, p, amp)
	if s.hasWings then
		-- Laufvogel: Flügel zum Balancieren leicht abspreizen
		local f = 0.08 * amp * abs(sin(p))
		rot(s, "WingL", w, 0, 0, -f)
		rot(s, "WingR", w, 0, 0, f)
	end
end

WALKS.quad = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	legPair(s, w, p, P.hindSwing * amp, P.hindKnee * amp, HIND, s.splayHind, 1)
	legPair(s, w, p - P.frontLag, P.frontSwing * amp, P.frontKnee * amp, FRONT, s.splayFront, 1)
	bodyWalk(s, w, p, amp)
	neckWalk(s, w, p, amp)
	tailWalk(s, w, p, amp)
	armsWalk(s, w, p, amp, "ArmUpperL", "ArmUpperR", "ArmLowerL", "ArmLowerR")
end

WALKS.sprawl = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	legPair(s, w, p, P.hindSwing * amp, P.hindKnee * amp, HIND, s.splayHind, 1)
	legPair(s, w, p - P.frontLag, P.frontSwing * amp, P.frontKnee * amp, FRONT, s.splayFront, 1)
	bodyWalk(s, w, p, amp)
	-- Rumpf schlängelt seitlich, Hals gleicht aus (Kopf bleibt vorn), Schwanz folgt kräftiger
	local und = P.undulate * amp * sin(p)
	rot(s, "Body", w, 0, und, 0)
	chain(s, s.neck, w, 0, -und * 0.9, 0)
	rot(s, "Head", w, 0, -und * 0.3, 0)
	tailWalk(s, w, p, amp)
end

WALKS.knuckle = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	legPair(s, w, p, P.hindSwing * amp, P.hindKnee * amp, HIND, s.splayHind, 1)
	-- Arme laufen als Vorderbeine gegengleich zum Bein derselben Seite (Phase + π)
	legPair(s, w, p + PI, P.armSwing * amp, P.hindKnee * 0.5 * amp, ARMS_AS_LEGS, 0, -1)
	bodyWalk(s, w, p, amp)
	neckWalk(s, w, p, amp)
	tailWalk(s, w, p, amp)
end

WALKS.hop = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	local sn, cs = sin(p), cos(p)
	local air = max(0, sn) -- Flugphase
	local A = P.hindSwing * amp
	local K = P.hindKnee * amp
	-- p = 0 Absprung (Beine hinten, gestreckt), p = π Landung (Beine vorn), danach Einfedern
	local thigh = -A * cs
	local knee = -K * (0.5 + 0.5 * sin(p + PI))
	local foot = -(thigh * (1 - s.splayHind) + knee) * P.footComp
	limb(s, "LegUpperL", w, thigh, K * 0.4 * air, s.splayHind, -1)
	limb(s, "LegUpperR", w, thigh, K * 0.4 * air, s.splayHind, 1)
	rot(s, "LegLowerL", w, knee, 0, 0)
	rot(s, "LegLowerR", w, knee, 0, 0)
	rot(s, "FootL", w, foot, 0, 0)
	rot(s, "FootR", w, foot, 0, 0)
	move(s, "Body", w, 0, P.hopHeight * s.hipH * amp * air, 0)
	rot(s, "Body", w, -0.1 * amp * cs, 0, 0)
	-- Schwanz als Gegengewicht, Kopf bleibt waagrecht
	chain(s, s.tail, w, 0.22 * amp * cs, 0, 0)
	chain(s, s.neck, w, 0.08 * amp * cs, 0, 0)
	-- Arme angezogen
	rot(s, "ArmUpperL", w, 0.25 * amp, 0, 0)
	rot(s, "ArmUpperR", w, 0.25 * amp, 0, 0)
	rot(s, "ArmLowerL", w, 0.2 * amp, 0, 0)
	rot(s, "ArmLowerR", w, 0.2 * amp, 0, 0)
	-- Frosch: Vorderbeine greifen im Flug nach vorn
	local reach = 0.45 * amp * air - 0.15 * amp * (1 - air)
	limb(s, "FrontUpperL", w, reach, 0.15 * air, s.splayFront, -1)
	limb(s, "FrontUpperR", w, reach, 0.15 * air, s.splayFront, 1)
end

WALKS.fly = function(s, w)
	local P = s.P
	local amp = s.walkAmp
	local fp = s.flapPhase
	if s.wingsDown then
		flap(s, w, fp, P.wingFlapWalk * amp * 0.5)
	else
		flap(s, w, fp, P.wingFlapWalk * amp)
	end
	-- Körper hebt sich beim Abschlag leicht
	move(s, "Body", w, 0, 0.03 * s.height * amp * cos(fp), 0)
	rot(s, "Body", w, -0.05 * amp + 0.03 * sin(fp), 0, 0)
	-- Beine angezogen nach hinten
	rot(s, "LegUpperL", w, -0.5, 0, 0)
	rot(s, "LegUpperR", w, -0.5, 0, 0)
	rot(s, "LegLowerL", w, -0.3, 0, 0)
	rot(s, "LegLowerR", w, -0.3, 0, 0)
	rot(s, "FootL", w, 0.4, 0, 0)
	rot(s, "FootR", w, 0.4, 0, 0)
	-- Hals gestreckt, Kopf ruhig
	chain(s, s.neck, w, -0.06 * amp, 0, 0)
	rot(s, "Head", w, 0.06 * amp - 0.03 * sin(fp), 0, 0)
	wave(s, s.tail, w, 2, P.tailWag * 0.5, s.walkPhase, P.tailLag)
end

WALKS.wingWalk = function(s, w)
	-- Vierbeinig auf den gefalteten Flügeln: WingL/R schwingen wie Vorderbeine (um X),
	-- WingTip (Hand am Boden) gleicht aus. Kein Schlag um Z ausser einem kleinen Anheben beim Vorschwingen.
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	legPair(s, w, p, P.hindSwing * amp, P.hindKnee * amp, HIND, s.splayHind, 1)
	local pf = p - P.frontLag
	local sn, cs = sin(pf), cos(pf)
	local A = P.frontSwing * amp
	local swingL, swingR = A * sn, -A * sn
	local liftL, liftR = 0.06 * amp * max(0, cs), 0.06 * amp * max(0, -cs)
	rot(s, "WingL", w, swingL, 0, -liftL)
	rot(s, "WingR", w, swingR, 0, liftR)
	rot(s, "WingTipL", w, -swingL * P.footComp, 0, liftL)
	rot(s, "WingTipR", w, -swingR * P.footComp, 0, -liftR)
	bodyWalk(s, w, p, amp)
	neckWalk(s, w, p, amp)
	tailWalk(s, w, p, amp)
end

WALKS.flipperWalk = function(s, w)
	-- Beine an den Flossen-Gelenken (Nothosaurus): Flossen schwingen wie Spreizbeine im Kreuzgang
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	local sp = P.flipperSplay
	legPair(s, w, p, P.hindSwing * amp, P.hindSwing * 0.6 * amp, FLIP_BACK, sp, 1)
	legPair(s, w, p - P.frontLag, P.frontSwing * amp, P.frontSwing * 0.6 * amp, FLIP_FRONT, sp, 1)
	bodyWalk(s, w, p, amp)
	local und = P.undulate * amp * sin(p)
	rot(s, "Body", w, 0, und, 0)
	chain(s, s.neck, w, 0, -und * 0.9, 0)
	tailWalk(s, w, p, amp)
end

WALKS.swim = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	local style = P.swimStyle
	if style == "whale" then
		-- Wal: Schwanz schlägt auf und ab
		wave(s, s.tail, w, 1, P.tailWag * amp, p, P.tailLag)
		rot(s, "Body", w, -0.04 * amp * sin(p + 0.6), 0, 0)
		chain(s, s.neck, w, 0.03 * amp * sin(p + 1.2), 0, 0)
		flippers(s, w, p, P.flipperAmp * 0.5 * amp, "tail")
	elseif style == "flipper" then
		-- Plesiosaurier/Pliosaurier: Vortrieb über die Flossen, Schwanz steuert nur
		flippers(s, w, p, P.flipperAmp * amp, "flipper")
		wave(s, s.tail, w, 2, P.tailWag * amp, p, P.tailLag)
		move(s, "Body", w, 0, 0.025 * s.hipH * amp * sin(2 * p), 0)
		chain(s, s.neck, w, 0.02 * amp * sin(2 * p + 0.5), 0.03 * amp * sin(p * 0.5), 0)
	else
		-- Schwanz-Schwimmer (Mosasaurus, Ichthyosaurier, Hai)
		wave(s, s.tail, w, 2, P.tailWag * amp, p, P.tailLag)
		local und = P.undulate * amp * sin(p)
		rot(s, "Body", w, 0, -und, 0)
		chain(s, s.neck, w, 0, und * 0.6, 0)
		rot(s, "Head", w, 0, und * 0.3, 0)
		flippers(s, w, p, P.flipperAmp * amp, "tail")
	end
	rot(s, "Jaw", w, -0.03 * amp * (0.5 + 0.5 * sin(p)), 0, 0)
end

WALKS.slither = function(s, w)
	local P = s.P
	local p, amp = s.walkPhase, s.walkAmp
	-- laufende Welle über Body + Tail1..TailN (vom Kopf zur Schwanzspitze)
	wave(s, s.bodyChain, w, 2, P.undulate * amp, p, P.tailLag)
	-- Hals gleicht aus, Kopf schaut nach vorn
	chain(s, s.neck, w, 0, -P.undulate * 0.35 * amp * sin(p + P.tailLag), 0)
	rot(s, "Head", w, 0.03 * amp * sin(2 * p), -P.undulate * 0.15 * amp * sin(p), 0)
end

WALKS.none = function(s, w)
	local p, amp = s.walkPhase, s.walkAmp
	move(s, "Body", w, 0, 0.03 * s.hipH * amp * sin(2 * p), 0)
	rot(s, "Body", w, 0, 0.04 * amp * sin(p), 0)
end

function Locomotion.walk(s: State, _track: any, _t: number, w: number)
	local fn = WALKS[s.gait] or WALKS.biped
	fn(s, w)
end

return Locomotion
