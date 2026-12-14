--!strict
--[[
	Animations/Actions – Einmal-Animationen: Attack, Special, Super, Hit, KO, Roar und Victory.

	Kampf-Bewegungen bestehen aus einem Stil (STYLES) mit zwei Posen:
	  a = Ausholen (0..1), b = Zuschlagen (0..1). Die Hüllkurven von Attack/Special/Super bestimmen,
	  wann a und b wirken; der Treffer-Zeitpunkt (Marker "Impact") liegt am Ende des Zuschlagens.
	SPECIAL_DEFS ergänzt Stile um Extras (Brüllen beim Ausholen, Kopfschütteln, Scharren, Drehung,
	Rollen, zweiter Schlag). Welcher Stil zu welchem Dino gehört: Profiles.luau (attack, special, super).

	Marker (opts.onMarker): "Impact" (Treffer), "Impact2" (zweiter Schlag), "RoarPeak", "Down" (K.O. am Boden),
	Victory je Stil: "Shockwave", "Stomp", "Firework", "Meteor", "Crown".
]]

local Config = require(script.Parent.Config)
local Rig = require(script.Parent.Rig)
local Locomotion = require(script.Parent.Locomotion)
-- Angriffsanimationen 11.12.2026: eigene Choreografie je Dino (Rezepte in AttackRecipes.luau)
local Choreo = require(script.Parent.Choreo)
local Attacks = require(script.Parent.Attacks)

type State = Rig.State

local rot = Rig.rot
local move = Rig.move
local chain = Rig.chain
local wave = Rig.wave
local limb = Rig.limb

local sin, abs, max, min, exp = math.sin, math.abs, math.max, math.min, math.exp
local PI = math.pi
local TWO_PI = PI * 2

local Actions = {}

-------------------------------------------------------------------------------- Kurven
local function smooth(x: number): number
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	return x * x * (3 - 2 * x)
end

--- 0 vor t0, 1 nach t1, weich dazwischen.
local function ramp(t: number, t0: number, t1: number): number
	if t1 <= t0 then
		return if t >= t1 then 1 else 0
	end
	return smooth((t - t0) / (t1 - t0))
end

--- Kurzer Stoss ab t0, klingt exponentiell ab.
local function impulse(t: number, t0: number, decay: number): number
	if t < t0 then
		return 0
	end
	local x = t - t0
	return min(x / 0.04, 1) * exp(-x * decay)
end

--- Ausholen/Zuschlagen-Hüllkurve: a steigt bis kurz vor dem Treffer, b ist beim Treffer 1 und
--- klingt nach holdFrac der Restzeit aus.
local function strikeEnv(t: number, L: number, I: number, holdFrac: number): (number, number)
	local strikeDur = min(I * 0.3, 0.2)
	local prepEnd = I - strikeDur
	local holdEnd = I + (L - I) * holdFrac
	local a = ramp(t, 0, prepEnd) * (1 - ramp(t, prepEnd, I))
	local b = ramp(t, prepEnd, I) * (1 - ramp(t, holdEnd, L))
	return a, b
end

-------------------------------------------------------------------------------- Helfer
local function neck(s: State, w: number, x: number, y: number, z: number)
	local na = s.P.neckAction
	chain(s, s.neck, w, x * na, y * na, z * na)
end

local function tail(s: State, w: number, x: number, y: number, z: number)
	chain(s, s.tail, w, x, y, z)
end

--- Kiefer öffnen (> 0) bzw. schliessen (< 0) relativ zur Ruhepose.
local function jaw(s: State, w: number, open: number)
	rot(s, "Jaw", w, -open, 0, 0)
end

local function both(s: State, base: string, w: number, x: number, y: number?, z: number?)
	local yy = y or 0
	local zz = z or 0
	rot(s, base .. "L", w, x, -yy, -zz)
	rot(s, base .. "R", w, x, yy, zz)
end

--- Hinterbeine schwingen (beide gleich), Spreizbeine korrekt um Y.
local function legs(s: State, w: number, swing: number)
	limb(s, "LegUpperL", w, swing, 0, s.splayHind, -1)
	limb(s, "LegUpperR", w, swing, 0, s.splayHind, 1)
end

local function fronts(s: State, w: number, swing: number)
	limb(s, "FrontUpperL", w, swing, 0, s.splayFront, -1)
	limb(s, "FrontUpperR", w, swing, 0, s.splayFront, 1)
end

--- Rumpf um die Hüfte kippen (+ = Vorderteil hoch). Die Hinterbeine bleiben senkrecht stehen.
local function pitchBody(s: State, w: number, angle: number)
	rot(s, "Body", w, angle, 0, 0)
	rot(s, "LegUpperL", w, -angle, 0, 0)
	rot(s, "LegUpperR", w, -angle, 0, 0)
end

--- Flügel aufspannen (v > 0 = hoch). Nicht bei gefalteten Flügeln mit Händen am Boden.
local function spread(s: State, w: number, v: number)
	if not s.hasWings or not s.P.wingSpread or s.gait == "wingWalk" then
		return
	end
	rot(s, "WingL", w, 0, 0, -v)
	rot(s, "WingR", w, 0, 0, v)
	rot(s, "WingTipL", w, 0, 0, -0.5 * v)
	rot(s, "WingTipR", w, 0, 0, 0.5 * v)
end

local function finsOut(s: State, w: number, v: number)
	rot(s, "FlipperFrontL", w, 0, 0, -v)
	rot(s, "FlipperFrontR", w, 0, 0, v)
end

-------------------------------------------------------------------------------- Brüllen (Pose)
--- Brüll-Pose mit Stärke r (0..1), t für Vibrato. Stil aus Profil (roarStyle).
local function roarPose(s: State, w: number, r: number, t: number)
	if r <= 0 then
		return
	end
	local P = s.P
	local style = P.roarStyle
	local vib = sin(t * 26) * 0.05 * r
	if style == "rear" then
		-- Aufrichten auf die Hinterbeine (Bär, Riesenfaultier, Chalicotherium)
		local up = 0.75 * P.rearUp * r
		pitchBody(s, w, up)
		move(s, "Body", w, 0, 0.1 * P.rearUp * r * s.hipH, 0)
		neck(s, w, -up * 0.6, 0, 0)
		rot(s, "Head", w, 0.15 * r, vib, 0)
		both(s, "FrontUpper", w, 0.9 * r, 0, 0.2 * r)
		both(s, "FrontLower", w, -0.5 * r)
		both(s, "ArmUpper", w, 1.2 * r, 0, 0.35 * r)
		both(s, "ArmLower", w, 0.4 * r)
		tail(s, w, 0.15 * r, 0, 0)
		jaw(s, w, P.jawRoar * r)
	elseif style == "chestBeat" then
		-- Brust trommeln (Gigantopithecus): Arme abwechselnd vor die Brust
		pitchBody(s, w, 0.18 * r)
		local beat = sin(t * 13)
		rot(s, "ArmUpperL", w, (1.2 + 0.35 * beat) * r, 0, 0.55 * r)
		rot(s, "ArmUpperR", w, (1.2 - 0.35 * beat) * r, 0, -0.55 * r)
		both(s, "ArmLower", w, 1.0 * r)
		neck(s, w, -0.1 * r, 0, 0)
		rot(s, "Head", w, 0.3 * r, vib, 0)
		jaw(s, w, P.jawRoar * r)
	elseif style == "hiss" then
		-- Schlange: Hals höher, Maul weit auf, Schwanzspitze zittert
		chain(s, s.neck, w, 0.25 * r * P.neckAction, 0, 0)
		rot(s, "Head", w, -0.12 * r, vib * 0.5, 0)
		jaw(s, w, P.jawRoar * r)
		wave(s, s.tail, w, 2, 0.06 * r, t * 30, 0.5)
	else
		pitchBody(s, w, 0.06 * (0.5 + P.rearUp) * r)
		move(s, "Body", w, 0, 0.03 * r * s.hipH, 0)
		neck(s, w, 0.15 * r, 0, 0)
		rot(s, "Head", w, 0.22 * r, vib, 0)
		jaw(s, w, P.jawRoar * r)
		tail(s, w, -0.1 * r, 0, 0)
		rot(s, "ArmUpperL", w, 0.35 * r, 0, -0.25 * r)
		rot(s, "ArmUpperR", w, 0.35 * r, 0, 0.25 * r)
		spread(s, w, (0.6 + 0.08 * sin(t * 18)) * r)
		finsOut(s, w, 0.3 * r)
		if s.gait == "swim" then
			rot(s, "Body", w, 0.15 * r, 0, 0) -- Kopf aus dem Wasser
		end
	end
end
Actions.roarPose = roarPose

-------------------------------------------------------------------------------- Stile
-- fn(s, w, a, b, t, k): a = Ausholen, b = Zuschlagen, t = Clip-Zeit, k = Stärke
local STYLES: { [string]: (State, number, number, number, number, number) -> () } = {}

STYLES.bite = function(s, w, a, b, _t, k)
	local P = s.P
	move(s, "Body", w, 0, 0, (0.03 * a - 0.07 * b) * s.length * k)
	pitchBody(s, w, (0.05 * a - 0.1 * b) * k)
	neck(s, w, (0.15 * a - 0.22 * b) * k, 0, 0)
	rot(s, "Head", w, (0.15 * a - 0.08 * b) * k, 0, 0)
	jaw(s, w, P.jawBite * a * k - P.jawClose * b)
	tail(s, w, (-0.04 * a - 0.12 * b) * k, 0, 0)
	both(s, "LegLower", w, -0.15 * a * k)
	fronts(s, w, (-0.1 * a + 0.1 * b) * k)
	both(s, "ArmUpper", w, (0.2 * a + 0.35 * b) * k)
	spread(s, w, 0.3 * a * k)
end

STYLES.pounce = function(s, w, a, b, _t, k)
	local P = s.P
	move(s, "Body", w, 0, (-0.12 * a + 0.22 * b) * s.hipH * k, -0.12 * b * s.length * k)
	rot(s, "Body", w, (0.06 * a - 0.15 * b) * k, 0, 0)
	legs(s, w, (0.25 * a + 0.6 * b) * k)
	both(s, "LegLower", w, (-0.55 * a + 0.15 * b) * k)
	both(s, "Foot", w, (0.3 * a - 0.3 * b) * k)
	fronts(s, w, (-0.2 * a + 0.7 * b) * k)
	both(s, "FrontLower", w, (-0.3 * a + 0.2 * b) * k)
	both(s, "ArmUpper", w, (0.9 * a - 0.4 * b) * k)
	both(s, "ArmLower", w, (0.3 * a - 0.2 * b) * k)
	neck(s, w, (0.1 * a - 0.12 * b) * k, 0, 0)
	rot(s, "Head", w, (0.1 * a - 0.05 * b) * k, 0, 0)
	jaw(s, w, P.jawBite * a * k - P.jawClose * b)
	tail(s, w, (0.05 * a - 0.2 * b) * k, 0, 0)
	spread(s, w, 0.4 * (a + b) * k)
end

STYLES.charge = function(s, w, a, b, _t, k)
	move(s, "Body", w, 0, -0.03 * a * s.hipH * k, (0.04 * a - 0.11 * b) * s.length * k)
	pitchBody(s, w, (-0.04 * a - 0.05 * b) * k)
	neck(s, w, (-0.25 * a - 0.08 * b) * k, 0, 0)
	rot(s, "Head", w, (-0.25 * a + 0.35 * b) * k, 0, 0)
	jaw(s, w, 0.15 * b * k)
	fronts(s, w, (-0.12 * a + 0.15 * b) * k)
	legs(s, w, (0.1 * a - 0.2 * b) * k)
	tail(s, w, (-0.05 * a - 0.08 * b) * k, 0, 0)
end

STYLES.tailSwing = function(s, w, a, b, _t, k)
	local swing = (-0.6 * a + 1.1 * b) * k
	rot(s, "Body", w, 0, (0.15 * a - 0.22 * b) * k, (0.04 * b - 0.03 * a) * k)
	tail(s, w, -0.08 * b * k, swing, 0)
	neck(s, w, 0, (0.15 * a - 0.12 * b) * k, 0)
	rot(s, "Head", w, 0, 0.1 * a * k, 0)
	legs(s, w, 0.05 * b * k)
	jaw(s, w, 0.1 * b * k)
end

STYLES.stomp = function(s, w, a, b, _t, k)
	local P = s.P
	local r = P.rearUp
	if s.hasFront then
		-- vorne hochsteigen, Vorderbeine anziehen, dann aufstampfen
		pitchBody(s, w, (0.32 * r * a - 0.05 * b) * k)
		move(s, "Body", w, 0, (0.06 * a - 0.04 * b) * s.hipH * k, 0)
		fronts(s, w, (0.55 * a + 0.05 * b) * k)
		both(s, "FrontLower", w, -0.6 * a * k)
		neck(s, w, (-0.12 * r * a + 0.06 * b) * k, 0, 0)
		tail(s, w, 0.15 * a * k, 0, 0)
	else
		-- Zweibeiner: rechtes Bein heben und aufstampfen
		rot(s, "LegUpperR", w, (0.55 * a - 0.05 * b) * k, 0, 0)
		rot(s, "LegLowerR", w, -0.9 * a * k, 0, 0)
		rot(s, "FootR", w, 0.35 * a * k, 0, 0)
		rot(s, "Body", w, (0.08 * a - 0.05 * b) * k, 0, -0.06 * a * k)
		move(s, "Body", w, 0, -0.04 * b * s.hipH * k, 0)
	end
	rot(s, "Head", w, 0.1 * a * k, 0, 0)
	jaw(s, w, (0.25 * a + 0.1 * b) * k)
end

STYLES.headbutt = function(s, w, a, b, _t, k)
	local down = a + b
	move(s, "Body", w, 0, -0.06 * a * s.hipH * k, (0.05 * a - 0.12 * b) * s.length * k)
	pitchBody(s, w, (-0.05 * a - 0.08 * b) * k)
	neck(s, w, -0.3 * down * k, 0, 0)
	rot(s, "Head", w, -0.45 * down * k, 0, 0)
	legs(s, w, (0.2 * a - 0.25 * b) * k)
	both(s, "LegLower", w, (-0.35 * a + 0.1 * b) * k)
	fronts(s, w, (0.1 * a - 0.15 * b) * k)
	tail(s, w, -0.1 * down * k, 0, 0)
end

STYLES.armSwipe = function(s, w, a, b, _t, k)
	-- rechter Arm (sonst rechtes Vorderbein) ausholen und quer durchziehen
	local upper, lower = "ArmUpperR", "ArmLowerR"
	if not s.joints[upper] then
		upper, lower = "FrontUpperR", "FrontLowerR"
	end
	rot(s, upper, w, (1.3 * a - 0.35 * b) * k, 0, (0.35 * a - 0.25 * b) * k)
	rot(s, lower, w, (0.5 * a - 0.15 * b) * k, 0, 0)
	rot(s, "ArmUpperL", w, (0.2 * a + 0.35 * b) * k, 0, 0)
	rot(s, "Body", w, (0.04 * a - 0.07 * b) * k, (-0.15 * a + 0.22 * b) * k, 0)
	neck(s, w, 0, (-0.1 * a + 0.12 * b) * k, 0)
	jaw(s, w, 0.2 * (a + b) * k)
	tail(s, w, 0, (-0.15 * a + 0.25 * b) * k, 0)
end

STYLES.frontSwipe = function(s, w, a, b, _t, k)
	local P = s.P
	local r = P.rearUp
	pitchBody(s, w, (0.3 * r * a + 0.08 * r * b) * k)
	rot(s, "Body", w, 0, (-0.08 * a + 0.1 * b) * k, 0)
	move(s, "Body", w, 0, 0.05 * r * a * s.hipH * k, -0.04 * b * s.length * k)
	rot(s, "FrontUpperR", w, (1.1 * a - 0.2 * b) * k, 0, (0.25 * a - 0.2 * b) * k)
	rot(s, "FrontLowerR", w, (0.4 * a - 0.1 * b) * k, 0, 0)
	rot(s, "FrontUpperL", w, 0.3 * a * k, 0, 0)
	if not s.hasFront then
		rot(s, "ArmUpperR", w, (1.3 * a - 0.3 * b) * k, 0, (0.3 * a - 0.2 * b) * k)
	end
	neck(s, w, -0.15 * r * a * k, 0, 0)
	jaw(s, w, 0.35 * a * k - P.jawClose * 0.5 * b)
	tail(s, w, 0.1 * r * a * k, 0, 0)
end

STYLES.rearSwipe = function(s, w, a, b, _t, k)
	local P = s.P
	local r = P.rearUp
	local up = a + b * 0.6
	pitchBody(s, w, 0.55 * r * up * k)
	move(s, "Body", w, 0, 0.1 * r * up * s.hipH * k, -0.05 * b * s.length * k)
	-- Arme bzw. Vorderbeine hoch, dann herunterschlagen
	both(s, "ArmUpper", w, (1.5 * a - 0.3 * b) * k, 0, 0.3 * a * k)
	both(s, "ArmLower", w, 0.4 * a * k)
	fronts(s, w, (1.1 * a - 0.2 * b) * k)
	both(s, "FrontLower", w, 0.3 * a * k)
	neck(s, w, -0.35 * r * up * k, 0, 0)
	rot(s, "Head", w, 0.1 * a * k, 0, 0)
	jaw(s, w, P.jawRoar * 0.7 * a * k)
	tail(s, w, 0.15 * r * up * k, 0, 0)
end

STYLES.kick = function(s, w, a, b, _t, k)
	-- auf den Schwanz lehnen, beide Beine nach vorn treten (Känguru)
	pitchBody(s, w, (0.22 * a + 0.32 * b) * k)
	move(s, "Body", w, 0, (0.02 * a + 0.1 * b) * s.hipH * k, 0)
	legs(s, w, (0.35 * a + 1.0 * b) * k)
	both(s, "LegLower", w, (-0.9 * a + 0.1 * b) * k)
	both(s, "Foot", w, (0.3 * a - 0.4 * b) * k)
	tail(s, w, 0.22 * (a + b) * k, 0, 0)
	both(s, "ArmUpper", w, (0.5 * a + 0.2 * b) * k)
	neck(s, w, -0.2 * (a + b) * k, 0, 0)
	jaw(s, w, 0.1 * b * k)
end

STYLES.smash = function(s, w, a, b, _t, k)
	-- beide Arme über den Kopf, dann auf den Boden schlagen
	local P = s.P
	local armK = min(k, 1.15)
	pitchBody(s, w, (0.12 * a - 0.22 * b) * k)
	move(s, "Body", w, 0, (0.04 * a - 0.05 * b) * s.hipH * k, -0.04 * b * s.length * k)
	both(s, "ArmUpper", w, (2.4 * a - 0.15 * b) * armK)
	both(s, "ArmLower", w, (0.4 * a - 0.1 * b) * armK)
	neck(s, w, (0.1 * a - 0.1 * b) * k, 0, 0)
	rot(s, "Head", w, 0.15 * a * k, 0, 0)
	jaw(s, w, P.jawRoar * 0.8 * a * k - P.jawClose * 0.5 * b)
end

STYLES.peck = function(s, w, a, b, _t, k)
	local P = s.P
	neck(s, w, (0.25 * a - 0.4 * b) * k, 0, 0)
	rot(s, "Head", w, (0.2 * a - 0.25 * b) * k, 0, 0)
	jaw(s, w, P.jawBite * a * k - P.jawClose * b)
	pitchBody(s, w, (0.05 * a - 0.1 * b) * k)
	move(s, "Body", w, 0, 0, -0.04 * b * s.length * k)
	spread(s, w, (0.45 * a + 0.2 * b) * k)
	tail(s, w, -0.1 * b * k, 0, 0)
end

STYLES.lunge = function(s, w, a, b, _t, k)
	local P = s.P
	local hop = if s.gait == "hop" then 0.18 * b * s.hipH else 0
	move(s, "Body", w, 0, hop * k, (0.04 * a - 0.12 * b) * s.length * k)
	rot(s, "Body", w, 0, (0.08 * a - 0.05 * b) * k, 0)
	tail(s, w, 0, (-0.45 * a + 0.5 * b) * k, 0)
	neck(s, w, (0.08 * a - 0.06 * b) * k, -0.06 * a * k, 0)
	local twist = if s.gait == "sprawl" or s.gait == "flipperWalk" then 0.12 * b else 0
	rot(s, "Head", w, 0.1 * a * k, 0, twist * k)
	jaw(s, w, P.jawBite * 1.15 * a * k - P.jawClose * b)
	finsOut(s, w, (0.3 * a - 0.15 * b) * k)
	legs(s, w, (0.15 * a - 0.4 * b) * k)
	fronts(s, w, (-0.1 * a + 0.3 * b) * k)
end

STYLES.strike = function(s, w, a, b, _t, k)
	-- Hals zurückziehen, dann vorschnellen (Schlange, Langhälse)
	local P = s.P
	chain(s, s.neck, w, (0.35 * a - 0.45 * b) * k * P.neckAction, 0, 0)
	rot(s, "Head", w, (-0.25 * a + 0.15 * b) * k, 0, 0)
	jaw(s, w, P.jawRoar * a * k - P.jawClose * b)
	move(s, "Body", w, 0, 0, (0.03 * a - 0.07 * b) * s.length * k)
	if s.gait == "slither" then
		-- S-Kurve im Hals beim Ausholen, Körper stemmt sich
		wave(s, s.neck, w * a, 2, 0.6 * k, PI * 0.5, 1.6)
		tail(s, w, 0, 0.15 * (a - b) * k, 0)
	end
	spread(s, w, 0.3 * a * k)
end

STYLES.shakeBite = function(s, w, a, b, t, k)
	STYLES.lunge(s, w, a, b, t, k)
	local shake = b * 0.22 * k * sin(t * 26)
	rot(s, "Body", w, 0, shake * 0.5, 0)
	neck(s, w, 0, shake, 0)
	rot(s, "Head", w, 0, shake, shake * 0.5)
end

STYLES.tailSlap = function(s, w, a, b, _t, k)
	-- Biber: Schwanz hoch, dann auf den Boden klatschen
	tail(s, w, (-0.9 * a + 0.45 * b) * k, 0, 0)
	pitchBody(s, w, (-0.06 * a + 0.04 * b) * k)
	move(s, "Body", w, 0, -0.03 * b * s.hipH * k, 0)
	neck(s, w, 0.1 * a * k, 0, 0)
	jaw(s, w, 0.2 * a * k)
end

STYLES.wingGust = function(s, w, a, b, t, k)
	local P = s.P
	local flutter = a * 0.35 * sin(t * 14)
	local up = (0.85 * a - 0.45 * b) * k + flutter
	if s.hasWings and s.gait ~= "wingWalk" then
		rot(s, "WingL", w, 0, 0, -up)
		rot(s, "WingR", w, 0, 0, up)
		rot(s, "WingTipL", w, 0, 0, -0.6 * up)
		rot(s, "WingTipR", w, 0, 0, 0.6 * up)
	end
	move(s, "Body", w, 0, (0.12 * a + 0.05 * b) * s.hipH * k, -0.05 * b * s.length * k)
	neck(s, w, (0.2 * a - 0.35 * b) * k, 0, 0)
	rot(s, "Head", w, (0.1 * a - 0.2 * b) * k, 0, 0)
	jaw(s, w, P.jawBite * (a + 0.5 * b) * k)
	legs(s, w, (0.3 * a + 0.5 * b) * k)
	tail(s, w, -0.1 * a * k, 0, 0)
end

STYLES.breachBite = function(s, w, a, b, t, k)
	local P = s.P
	local thrash = a * 0.3 * sin(t * 11)
	rot(s, "Body", w, (0.4 * a - 0.15 * b) * k, 0, 0)
	move(s, "Body", w, 0, (0.18 * a - 0.04 * b) * s.hipH * k, -0.06 * b * s.length * k)
	tail(s, w, 0.15 * a * k, thrash * k, 0)
	neck(s, w, (-0.12 * a - 0.15 * b) * k, 0, 0)
	jaw(s, w, P.jawRoar * a * k - P.jawClose * b)
	finsOut(s, w, 0.4 * a * k)
	rot(s, "FlipperBackL", w, 0, 0, -0.3 * a * k)
	rot(s, "FlipperBackR", w, 0, 0, 0.3 * a * k)
end

Actions.STYLES = STYLES

-- Angriffsanimationen 11.12.2026: neue Grundbewegungen (gore, rake, tailWhip, neckSlam, dive, coil, trample,
-- hop, bodySlam, snap, flipperSlap, headSwing, clamp, wingBuffet, scoop, ram) aus Choreo.luau
for name, fn in Choreo.NEW_STYLES do
	if STYLES[name] == nil then
		STYLES[name] = fn
	end
end

--- Spezial-Bewegungen = Stil + Extras.
--- roar: brüllt beim Ausholen; shake: Kopfschütteln nach dem Treffer; paw: scharrt beim Ausholen;
--- spin: Rumpf dreht mit; roll: Rumpf rollt nach dem Treffer; double: zweiter Schlag (Marker "Impact2").
Actions.SPECIAL_DEFS = {
	roarBite = { style = "bite", roar = true, shake = true },
	leapSlash = { style = "pounce" },
	rearStomp = { style = "stomp", double = true },
	chargeRam = { style = "charge", paw = true },
	spinTail = { style = "tailSwing", spin = true },
	deathRoll = { style = "lunge", roll = true },
	wingGust = { style = "wingGust" },
	breachBite = { style = "breachBite" },
	coilStrike = { style = "strike", roar = true },
	headbuttCharge = { style = "headbutt", paw = true },
	rearSwipe = { style = "rearSwipe", roar = true },
	doubleKick = { style = "kick", double = true },
	smash = { style = "smash", roar = true },
	tailSlap = { style = "tailSlap", double = true },
} :: { [string]: { [string]: any } }

local function specialDef(name: string?, fallback: string): { [string]: any }
	if name then
		local d = (Actions.SPECIAL_DEFS :: any)[name]
		if d then
			return d
		end
		if STYLES[name] then
			return { style = name }
		end
	end
	return { style = if STYLES[fallback] then fallback else "bite" }
end

-------------------------------------------------------------------------------- Zeiten
local battleSuperImpact: number? = nil
local battleLoaded = false
local function superImpact(): number
	if Config.superImpactFromBattleConfig and not battleLoaded then
		battleLoaded = true
		local ok, value = pcall(function()
			local cfgModule = script.Parent.Parent:FindFirstChild("Config")
			local cfg: any = cfgModule and require(cfgModule :: ModuleScript)
			local battle = cfg and cfg.Battle
			return battle and battle.super and battle.super.windupSeconds
		end)
		if ok and type(value) == "number" and value > 0.3 then
			battleSuperImpact = value
		end
	end
	return battleSuperImpact or Config.clips.Super.impact
end

-------------------------------------------------------------------------------- Rezepte (Angriffsanimationen 11.12.2026)
local CHOREO_ENV = { STYLES = STYLES, roarPose = roarPose }

--[[
	Rezept-Teil und Zeitplan eines Kampf-Clips ("Attack", "Special", "Super") für ein Modell, nil ohne eigenes
	Rezept (dann gilt der Stil aus dem Profil wie bisher). Gesucht mit DinoId, sonst ModelId. Je Modell gemerkt.
]]
local function choreoOf(s: State?, name: string): (any?, any?)
	if s == nil or (name ~= "Attack" and name ~= "Special" and name ~= "Super") then
		return nil, nil
	end
	local st: any = s
	local cache = st.choreo
	if cache == nil then
		cache = {}
		st.choreo = cache
	end
	local entry = cache[name]
	if entry == nil then
		local id: string? = st.dinoId
		if not Attacks.has(id) then
			local mid = st.model:GetAttribute("ModelId")
			id = if type(mid) == "string" and Attacks.has(mid) then mid else nil
		end
		local part = if id then Attacks.part(id, name) else nil
		if part then
			entry = { part = part, plan = Choreo.plan(part, name, superImpact()) }
		else
			entry = false
		end
		cache[name] = entry
	end
	if entry == false then
		return nil, nil
	end
	return entry.part, entry.plan
end
Actions.choreoOf = choreoOf

--- Siegesanimationen (IDs wie Config.Battle.victoryAnimations). intro = einmalig, loop = danach wiederholt.
Actions.VICTORY = {
	RoarShockwave = { intro = 2.4, loop = 3.0, markers = { { 0.65, "Shockwave" } } },
	StompDust = { intro = 0, loop = 1.6, loopMarkers = { { 0.45, "Stomp" }, { 1.25, "Stomp" } } },
	BoneFireworks = { intro = 0, loop = 1.6, loopMarkers = { { 0.4, "Firework" } } },
	Meteor = { intro = 3.2, loop = 3.0, markers = { { 0.3, "Meteor" }, { 1.95, "Shockwave" } } },
	CrownDrop = { intro = 1.6, loop = 3.0, markers = { { 0.8, "Crown" } } },
	VictoryDance = { intro = 0, loop = 1.2 },
} :: { [string]: { [string]: any } }

export type Timing = {
	length: number,
	impact: number?,
	loop: boolean,
	hold: boolean,
	suppress: number,
	amp: number,
	style: string?,
	markers: { { t: number, name: string } },
	loopMarkers: { start: number, period: number, list: { { t: number, name: string } } }?,
}

--- Natürliche Zeiten einer Animation (s darf nil sein; dann ohne dino-spezifische Teile).
function Actions.timing(name: string, s: State?, opts: { [string]: any }?): Timing
	local clips: any = Config.clips
	local c: any = clips[name] or {}
	local t: Timing = {
		length = c.length or 1,
		impact = c.impact,
		loop = false,
		hold = false,
		suppress = c.suppress or 0.5,
		amp = c.amp or 1,
		style = nil,
		markers = {},
		loopMarkers = nil,
	}
	-- Angriffsanimationen 11.12.2026: eigenes Rezept -> Länge, Einschlag und alle Treffer-Marker aus dem Plan
	local cPart, cPlan = choreoOf(s, name)
	if cPart and cPlan then
		t.length = cPlan.length
		t.impact = cPlan.impact
		for _, m in cPlan.markers do
			table.insert(t.markers, { t = m.t, name = m.name })
		end
		return t
	end
	if name == "Super" then
		local I = superImpact()
		t.impact = I
		t.length = I + Config.superRecover
	end
	if name == "Attack" or name == "Special" or name == "Super" then
		table.insert(t.markers, { t = t.impact :: number, name = "Impact" })
		local P = s and s.P
		local defName = if P == nil then nil elseif name == "Attack" then nil elseif name == "Super" then (P.super or P.special) else P.special
		if name ~= "Attack" and P then
			local def = specialDef(defName, P.attack)
			if def.double or name == "Super" then
				table.insert(t.markers, { t = (t.impact :: number) + 0.3, name = "Impact2" })
			end
		end
	elseif name == "Roar" then
		table.insert(t.markers, { t = c.peak or 0.45, name = "RoarPeak" })
	elseif name == "KO" then
		t.hold = true
		table.insert(t.markers, { t = c.down or 1.0, name = "Down" })
	elseif name == "Victory" then
		local style = (opts and opts.style) or Config.defaultVictoryStyle
		local v = (Actions.VICTORY :: any)[style]
		if not v then
			style = Config.defaultVictoryStyle
			v = (Actions.VICTORY :: any)[style] or Actions.VICTORY.RoarShockwave
		end
		t.style = style
		t.loop = true
		t.length = v.intro + v.loop
		if v.markers then
			for _, m in v.markers do
				table.insert(t.markers, { t = m[1], name = m[2] })
			end
		end
		if v.loopMarkers then
			local list = {}
			for _, m in v.loopMarkers do
				table.insert(list, { t = m[1], name = m[2] })
			end
			t.loopMarkers = { start = v.intro, period = v.loop, list = list }
		end
	end
	return t
end

-------------------------------------------------------------------------------- Kampf-Clips
local function runStyle(s: State, w: number, def: { [string]: any }, a: number, b: number, t: number, k: number, I: number)
	local fn = STYLES[def.style] or STYLES.bite
	if def.double then
		-- zweiter Schlag: b sackt kurz ab und schlägt erneut zu
		local dip = ramp(t, I + 0.05, I + 0.17) * (1 - ramp(t, I + 0.17, I + 0.3))
		b *= 1 - 0.7 * dip
	end
	fn(s, w, a, b, t, k)
	if def.roar then
		roarPose(s, w * 0.7, a * ramp(t, 0, I * 0.5), t)
	end
	if def.shake then
		local sh = b * 0.18 * sin(t * 24)
		neck(s, w, 0, sh, 0)
		rot(s, "Head", w, 0, sh, 0)
	end
	if def.paw then
		local scrape = 0.35 * a * max(0, sin(t * 9))
		if s.hasFront then
			rot(s, "FrontUpperR", w, scrape, 0, 0)
			rot(s, "FrontLowerR", w, -scrape, 0, 0)
		else
			rot(s, "LegUpperR", w, scrape, 0, 0)
			rot(s, "LegLowerR", w, -scrape, 0, 0)
		end
	end
	if def.spin then
		rot(s, "Body", w, 0, (0.35 * a - 0.6 * b) * k, 0)
	end
	if def.roll then
		rot(s, "Body", w, 0, 0, 0.7 * b * sin(t * 12) * k)
	end
end

local function tremble(s: State, w: number, v: number, t: number)
	if v > 0 then
		rot(s, "Body", w, 0, 0.02 * v * sin(t * 31), 0.02 * v * sin(t * 37 + 1))
	end
end

function Actions.attack(s: State, track: any, t: number, w: number)
	local cPart, cPlan = choreoOf(s, "Attack")
	if cPart and cPlan then
		Choreo.run(CHOREO_ENV, s, cPart, cPlan, "Attack", t, w, track.amp)
		return
	end
	local L, I = track.length, track.impact or track.length * 0.45
	local a, b = strikeEnv(t, L, I, 0.25)
	local fn = STYLES[s.P.attack] or STYLES.bite
	fn(s, w, a, b, t, track.amp)
end

function Actions.special(s: State, track: any, t: number, w: number)
	local cPart, cPlan = choreoOf(s, "Special")
	if cPart and cPlan then
		Choreo.run(CHOREO_ENV, s, cPart, cPlan, "Special", t, w, track.amp)
		return
	end
	local L, I = track.length, track.impact or track.length * 0.6
	local def = specialDef(s.P.special, s.P.attack)
	local a, b = strikeEnv(t, L, I, if def.double then 0.5 else 0.3)
	tremble(s, w, a * 0.6, t)
	runStyle(s, w, def, a, b, t, track.amp, I)
end

function Actions.super(s: State, track: any, t: number, w: number)
	-- Angriffsanimationen 11.12.2026: Super spielt vorerst die Bubble-Attacke (Rezept-Feld super hängt später ein)
	local cPart, cPlan = choreoOf(s, "Super")
	if cPart and cPlan then
		Choreo.run(CHOREO_ENV, s, cPart, cPlan, "Super", t, w, track.amp)
		return
	end
	local L, I = track.length, track.impact or track.length * 0.65
	local def = specialDef(s.P.super or s.P.special, s.P.attack)
	local a, b = strikeEnv(t, L, I, 0.5)
	-- Kraft sammeln: ducken und zittern, in der Mitte brüllen, dann doppelter Schlag
	local gather = ramp(t, 0, I * 0.4) * (1 - ramp(t, I * 0.75, I))
	move(s, "Body", w, 0, -0.06 * gather * s.hipH, 0)
	both(s, "LegLower", w, -0.15 * gather)
	tremble(s, w, a * 1.2, t)
	local roarEnv = ramp(t, I * 0.25, I * 0.5) * (1 - ramp(t, I * 0.7, I * 0.85))
	roarPose(s, w * 0.8, roarEnv, t)
	local dip = ramp(t, I + 0.05, I + 0.17) * (1 - ramp(t, I + 0.17, I + 0.3))
	local d2 = table.clone(def)
	d2.double = false
	d2.roar = false
	runStyle(s, w, d2, a * (1 - roarEnv * 0.5), b * (1 - 0.7 * dip), t, track.amp, I)
end

-------------------------------------------------------------------------------- Treffer, K.O., Brüllen
function Actions.hit(s: State, track: any, t: number, w0: number)
	local w = w0 * track.amp
	local side = track.side or 0
	local e = ramp(t, 0, 0.06) * (1 - ramp(t, 0.1, track.length))
	local wob = sin(t * 30) * (1 - ramp(t, 0, 0.45)) * 0.04
	move(s, "Body", w, 0, -0.03 * e * s.hipH, 0.04 * e * s.length)
	rot(s, "Body", w, 0.08 * e, 0.05 * side * e, 0.08 * side * e + wob)
	neck(s, w, 0.18 * e, 0.12 * side * e, 0)
	rot(s, "Head", w, 0.12 * e, 0.1 * side * e, 0)
	jaw(s, w, 0.3 * e)
	tail(s, w, -0.15 * e, -0.1 * side * e, 0)
	both(s, "LegLower", w, -0.2 * e)
	both(s, "FrontLower", w, -0.15 * e)
	both(s, "ArmUpper", w, 0.4 * e)
	if s.gait ~= "wingWalk" then
		spread(s, w, 0.4 * e)
	end
	finsOut(s, w, 0.3 * e)
end

function Actions.ko(s: State, track: any, t: number, w0: number)
	local w = w0 * track.amp
	local D = (Config.clips.KO :: any).down or 1.0
	local side = if (track.side or 0) < 0 then -1 else 1
	local stagger = ramp(t, 0, 0.25) * (1 - ramp(t, 0.35, 0.6))
	local x = math.clamp((t - 0.3) / max(D - 0.3, 0.05), 0, 1)
	local f = x * x -- beschleunigt fallen
	local bounce = if t > D then 0.04 * sin((t - D) * 16) * exp(-(t - D) * 7) else 0
	local g = s.gait

	-- Taumeln
	rot(s, "Body", w, -0.06 * stagger, 0, 0.08 * side * stagger * sin(t * 9))
	neck(s, w, 0.15 * stagger, 0, 0)
	jaw(s, w, 0.3 * min(stagger + f, 1))

	if g == "swim" then
		-- Bauch nach oben, sinkt etwas
		rot(s, "Body", w, 0, 0, side * PI * 0.92 * f)
		move(s, "Body", w, 0, -0.15 * s.height * f, 0)
		tail(s, w, 0.1 * f, 0, 0)
		finsOut(s, w, -0.3 * f)
		neck(s, w, -0.1 * f, 0, 0)
	elseif g == "slither" then
		-- Kopf fällt zu Boden, Körper erschlafft (kein Rollen: der Körper liegt gewunden am Boden)
		neck(s, w, -0.75 * f, 0, 0)
		rot(s, "Head", w, -0.2 * f, 0, 0.3 * side * f)
		move(s, "Body", w, 0, -0.05 * s.hipH * f, 0)
		wave(s, s.tail, w, 2, 0.1 * (1 - f), t * 6, 0.8)
	elseif g == "fly" then
		-- Flügel hängen, fällt zur Seite
		rot(s, "WingL", w, 0, 0, 0.5 * f)
		rot(s, "WingR", w, 0, 0, -0.5 * f)
		rot(s, "WingTipL", w, 0, 0, 0.3 * f)
		rot(s, "WingTipR", w, 0, 0, -0.3 * f)
		rot(s, "Body", w, -0.1 * f, 0, side * 1.1 * f)
		move(s, "Body", w, 0, -max(s.hipH - s.bodyR, 0) * f + bounce * s.hipH, 0)
		both(s, "LegUpper", w, -0.3 * f)
		neck(s, w, -0.4 * f, 0, 0)
		rot(s, "Head", w, -0.2 * f, 0, 0)
	else
		local sprawled = g == "sprawl" or g == "flipperWalk"
		local drop = if sprawled then s.hipH * 0.25 * f else max(s.hipH - s.bodyR, 0) * f
		local roll = side * (if sprawled then 2.4 else 1.35) * f
		if g == "knuckle" then
			roll = side * 0.4 * f
			rot(s, "Body", w, -0.9 * f, 0, 0) -- fällt nach vorn aufs Gesicht
		end
		move(s, "Body", w, 0, -drop + bounce * s.hipH, 0)
		rot(s, "Body", w, -0.12 * f, 0, roll)
		legs(s, w, 0.6 * f)
		both(s, "LegLower", w, -1.0 * f)
		both(s, "Foot", w, 0.5 * f)
		fronts(s, w, 0.4 * f)
		both(s, "FrontLower", w, -0.9 * f)
		both(s, "ArmUpper", w, 0.5 * f)
		both(s, "ArmLower", w, 0.4 * f)
		if g == "wingWalk" then
			rot(s, "WingL", w, 0, 0, 0.25 * f)
			rot(s, "WingR", w, 0, 0, -0.25 * f)
		elseif s.hasWings then
			spread(s, w, -0.2 * f)
		end
		finsOut(s, w, -0.2 * f)
		neck(s, w, -0.3 * f, 0.15 * side * f, 0)
		rot(s, "Head", w, -0.25 * f, 0, 0.2 * side * f)
		tail(s, w, 0.12 * f, 0.15 * side * f, 0)
	end
end

function Actions.roar(s: State, track: any, t: number, w0: number)
	local w = w0 * track.amp
	local L = track.length
	local r = ramp(t, 0, 0.4) * (1 - ramp(t, L * 0.72, L))
	roarPose(s, w, r, t)
end

-------------------------------------------------------------------------------- Sieg
--- Stolze Haltung (Kopf hoch, Schwanz wedelt) – Grundpose zwischen den Sieges-Einlagen.
local function proud(s: State, w: number, t: number)
	if w <= 0 then
		return
	end
	local P = s.P
	pitchBody(s, w, 0.05)
	neck(s, w, 0.1, 0, 0)
	rot(s, "Head", w, 0.1 + 0.03 * sin(t * 2.2), 0.12 * sin(t * 0.9), 0)
	jaw(s, w, 0.08 + 0.05 * sin(t * 2.2))
	wave(s, s.tail, w, if P.swimStyle == "whale" and s.gait == "swim" then 1 else 2, 0.35, t * 3.2, P.tailLag)
	tail(s, w, -0.12, 0, 0)
	both(s, "ArmUpper", w, 0.25)
	spread(s, w, 0.25 + 0.1 * sin(t * 3))
	if s.gait == "swim" then
		Locomotion.flippers(s, w, t * 2, P.flipperAmp * 0.5, P.swimStyle)
	end
end

local function dance(s: State, w: number, t: number)
	local ph = t * TWO_PI / 1.2
	local sn = sin(ph)
	local hopK = if s.gait == "hop" then 0.15 else 0.06
	move(s, "Body", w, 0, hopK * s.hipH * abs(sn), 0)
	rot(s, "Body", w, 0, 0.22 * sn, 0.08 * math.cos(ph))
	neck(s, w, 0, -0.12 * sn, 0)
	rot(s, "Head", w, 0.15 * sin(ph * 2), -0.1 * sn, 0)
	jaw(s, w, 0.15)
	wave(s, s.tail, w, 2, 0.4, ph + PI, s.P.tailLag)
	rot(s, "ArmUpperL", w, 0.9 * max(0, sn), 0, 0)
	rot(s, "ArmUpperR", w, 0.9 * max(0, -sn), 0, 0)
	both(s, "ArmLower", w, 0.5)
	rot(s, "FrontUpperL", w, 0.35 * max(0, sn), 0, 0)
	rot(s, "FrontUpperR", w, 0.35 * max(0, -sn), 0, 0)
	rot(s, "FrontLowerL", w, -0.5 * max(0, sn), 0, 0)
	rot(s, "FrontLowerR", w, -0.5 * max(0, -sn), 0, 0)
	if not s.hasFront then
		rot(s, "LegUpperL", w, 0.25 * max(0, sn), 0, 0)
		rot(s, "LegUpperR", w, 0.25 * max(0, -sn), 0, 0)
		rot(s, "LegLowerL", w, -0.45 * max(0, sn), 0, 0)
		rot(s, "LegLowerR", w, -0.45 * max(0, -sn), 0, 0)
	end
	spread(s, w, 0.4 + 0.3 * sin(ph * 2))
	rot(s, "FlipperFrontL", w, 0, 0, -0.4 * sn)
	rot(s, "FlipperFrontR", w, 0, 0, 0.4 * sn)
	if s.gait == "slither" then
		wave(s, s.bodyChain, w, 2, 0.3, ph, s.P.tailLag)
	end
end

local GROUNDED: { [string]: boolean } = {
	biped = true,
	quad = true,
	sprawl = true,
	knuckle = true,
	hop = true,
	wingWalk = true,
	flipperWalk = true,
}

local function stompStep(s: State, w: number, lift: number, sideName: string, sideSign: number)
	if lift <= 0 then
		return
	end
	if s.hasFront then
		rot(s, "FrontUpper" .. sideName, w, 0.6 * lift, 0, 0)
		rot(s, "FrontLower" .. sideName, w, -0.8 * lift, 0, 0)
		pitchBody(s, w, 0.1 * lift)
		rot(s, "Body", w, 0, 0, 0.05 * sideSign * lift)
	elseif s.gait == "wingWalk" then
		rot(s, "Wing" .. sideName, w, 0.35 * lift, 0, 0)
		pitchBody(s, w, 0.08 * lift)
	else
		rot(s, "LegUpper" .. sideName, w, 0.55 * lift, 0, 0)
		rot(s, "LegLower" .. sideName, w, -0.9 * lift, 0, 0)
		rot(s, "Foot" .. sideName, w, 0.3 * lift, 0, 0)
		rot(s, "Body", w, 0, 0, 0.07 * sideSign * lift)
	end
end

function Actions.victory(s: State, track: any, t: number, w0: number)
	local w = w0 * track.amp
	local style = track.style or Config.defaultVictoryStyle
	local v = (Actions.VICTORY :: any)[style] or Actions.VICTORY.RoarShockwave
	local intro: number = v.intro
	local loopLen: number = v.loop
	local lt = if t < intro then -1 else (t - intro) % loopLen -- Zeit in der Schleife (-1 = noch Intro)

	if style == "VictoryDance" then
		dance(s, w, t)
		return
	end

	if style == "StompDust" then
		if not GROUNDED[s.gait] then
			dance(s, w, t)
			return
		end
		proud(s, w * 0.6, t)
		local l1 = ramp(lt, 0.0, 0.3) * (1 - ramp(lt, 0.35, 0.45))
		local l2 = ramp(lt, 0.8, 1.1) * (1 - ramp(lt, 1.15, 1.25))
		stompStep(s, w, l1, "L", -1)
		stompStep(s, w, l2, "R", 1)
		local thud = impulse(lt, 0.45, 12) + impulse(lt, 1.25, 12)
		move(s, "Body", w, 0, -0.05 * s.hipH * thud, 0)
		jaw(s, w, 0.2 * thud)
		return
	end

	if style == "BoneFireworks" then
		proud(s, w * 0.7, t)
		local hop = abs(sin(t * PI / 0.8))
		move(s, "Body", w, 0, 0.06 * s.hipH * hop, 0)
		neck(s, w, 0.15, 0, 0)
		rot(s, "Head", w, 0.25, 0, 0)
		both(s, "ArmUpper", w, 0.6 * hop)
		return
	end

	-- RoarShockwave, Meteor, CrownDrop: Einlage im Intro, danach stolz
	local proudW = if t >= intro then 1 else ramp(t, intro - 0.6, intro)
	proud(s, w * proudW, t)
	if t < intro then
		if style == "Meteor" then
			-- in den Himmel schauen, dann brüllen
			local look = ramp(t, 0, 0.6) * (1 - ramp(t, 1.3, 1.6))
			neck(s, w, 0.3 * look, 0, 0)
			rot(s, "Head", w, 0.45 * look, 0.1 * look * sin(t * 1.5), 0)
			pitchBody(s, w, 0.08 * look)
			local r = ramp(t, 1.5, 1.8) * (1 - ramp(t, 2.6, 3.2))
			roarPose(s, w, r, t)
		elseif style == "CrownDrop" then
			-- hochschauen, Krone landet (Marker "Crown" bei 0.8 s), Kopf nickt ein
			local look = ramp(t, 0, 0.6) * (1 - ramp(t, 0.8, 1.0))
			neck(s, w, 0.15 * look, 0, 0)
			rot(s, "Head", w, 0.3 * look, 0, 0)
			local dip = impulse(t, 0.8, 8)
			rot(s, "Head", w, -0.3 * dip, 0, 0)
			neck(s, w, -0.15 * dip, 0, 0)
			move(s, "Body", w, 0, -0.03 * s.hipH * dip, 0)
		else
			-- RoarShockwave
			local r = ramp(t, 0.15, 0.55) * (1 - ramp(t, 1.7, 2.3))
			roarPose(s, w, r, t)
		end
	end
end

return Actions
