--!strict
--[[
	Animations/Choreo – eigene Angriffs-Choreografien je Dino (Angriffsanimationen 11.12.2026).

	Ein Rezept (Animations/AttackRecipes.luau, gelesen über Animations/Attacks.luau) beschreibt den Normalangriff
	("Attack") und die Bubble-Attacke ("Special"; "Super" spielt vorerst dieselbe) als Folge von Schlägen (Beats).
	Jeder Beat nutzt eine Grundbewegung aus Actions.STYLES (bite, pounce, … und die neuen Bewegungen hier unten) mit
	eigener Ausholen/Zuschlagen-Hüllkurve. Darüber liegen Zusätze, die den Angriff eines Dinos unverwechselbar
	machen: Tempo, Reichweite (Ausfallschritt), Ausholweg, Kopfhaltung (tilt), Sprung, Drehung, Aufrichten,
	Brüllen mitten im Angriff, Rumpf-Verdrehung und die Nachbewegung (follow).

	Rezept-Felder (alle optional ausser move):
	  move     Grundbewegung (Name in Actions.STYLES) oder Liste je Beat { "bite", "tailWhip", … }
	  hits     Zahl der Schläge 1..4 (Marker "Impact", "Impact2", "Impact3", "Impact4")
	  tempo    Wiedergabe-Faktor (1 = normal, > 1 schneller)
	  reach    zusätzlicher Ausfallschritt nach vorn (0 = keiner, 1 = kräftig)
	  windup   Stärke des Ausholens (1 = Standard)
	  power    Stärke des Zuschlagens (1 = Standard)
	  gap      Abstand zwischen zwei Schlägen in Sekunden (Standard 0.2 bzw. 0.26 bei der Bubble-Attacke)
	  tilt     Kopf/Hals seitlich beim Zuschlagen (Radiant, Vorzeichen = Seite), wechselt je Beat die Seite
	  jump     0..1 Sprung zum ersten Schlag     spin  Anzahl Drehungen um die Hochachse beim ersten Schlag
	  rear     0..1 Aufrichten vor dem ersten Schlag    roar  true: Brüllen beim Ausholen (Bubble: Aufladen)
	  roarMid  true: Brüllen zwischen Schlag 1 und 2    twist Rumpf-Rolle beim Zuschlagen (Radiant)
	  follow   Nachbewegung: "settle" (Standard), "shake", "hop", "roar", "recoil", "stomp", "tailFlick",
	           "proud", "spinBack"
	Zeiten (natürlich, vor opts.impactTime/speed): erster Schlag Attack 0.30 s (+ Ausholen/Sprung/Aufrichten),
	Bubble 0.95 s, Super Config.Battle.super.windupSeconds; Erholung Attack 0.34 s, Bubble 0.62 s, je + follow.
]]

local Rig = require(script.Parent.Rig)

type State = Rig.State

local rot = Rig.rot
local move = Rig.move
local chain = Rig.chain
local wave = Rig.wave
local limb = Rig.limb

local sin, max, min, exp, clamp = math.sin, math.max, math.min, math.exp, math.clamp
local PI = math.pi
local TWO_PI = PI * 2

local Choreo = {}

-------------------------------------------------------------------------------- Kurven
local function smooth(x: number): number
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	return x * x * (3 - 2 * x)
end

local function ramp(t: number, t0: number, t1: number): number
	if t1 <= t0 then
		return if t >= t1 then 1 else 0
	end
	return smooth((t - t0) / (t1 - t0))
end

--- Glocke: 0 vor t0, 1 in der Mitte, 0 nach t1.
local function bump(t: number, t0: number, t1: number): number
	if t <= t0 or t >= t1 then
		return 0
	end
	return sin(PI * (t - t0) / (t1 - t0))
end

Choreo.smooth = smooth
Choreo.ramp = ramp
Choreo.bump = bump

-------------------------------------------------------------------------------- Helfer (wie in Actions)
local function neck(s: State, w: number, x: number, y: number, z: number)
	local na = s.P.neckAction
	chain(s, s.neck, w, x * na, y * na, z * na)
end

local function tail(s: State, w: number, x: number, y: number, z: number)
	chain(s, s.tail, w, x, y, z)
end

local function jaw(s: State, w: number, open: number)
	rot(s, "Jaw", w, -open, 0, 0)
end

local function both(s: State, base: string, w: number, x: number, y: number?, z: number?)
	local yy = y or 0
	local zz = z or 0
	rot(s, base .. "L", w, x, -yy, -zz)
	rot(s, base .. "R", w, x, yy, zz)
end

local function legs(s: State, w: number, swing: number)
	limb(s, "LegUpperL", w, swing, 0, s.splayHind, -1)
	limb(s, "LegUpperR", w, swing, 0, s.splayHind, 1)
end

local function fronts(s: State, w: number, swing: number)
	limb(s, "FrontUpperL", w, swing, 0, s.splayFront, -1)
	limb(s, "FrontUpperR", w, swing, 0, s.splayFront, 1)
end

local function pitchBody(s: State, w: number, angle: number)
	rot(s, "Body", w, angle, 0, 0)
	rot(s, "LegUpperL", w, -angle, 0, 0)
	rot(s, "LegUpperR", w, -angle, 0, 0)
end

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

-------------------------------------------------------------------------------- Neue Grundbewegungen
-- Seite des aktuellen Beats (-1 links, +1 rechts). Wird von run() vor jedem Stil-Aufruf gesetzt.
local curSide = 1

local NEW: { [string]: (State, number, number, number, number, number) -> () } = {}

-- Open the wing fan and lift the horns, then drive down as the volley lands.
NEW.solarDive = function(s, w, a, b, _t, k)
	move(s, "Body", w, 0, (0.15*a - 0.13*b)*s.hipH*k, (0.036*a - 0.076*b)*s.length*k)
	pitchBody(s, w, (0.1*a - 0.09*b)*k)
	neck(s, w, (0.17*a - 0.15*b)*k, 0, 0)
	rot(s, "Head", w, (0.13*a - 0.16*b)*k, 0, 0)
	fronts(s, w, (.32*a - .22*b)*k)
	legs(s, w, (-.09*a + .13*b)*k)
	spread(s, w, -.54*a + .08*b)
	tail(s, w, (.11*a - .12*b)*k, 0, 0)
	jaw(s, w, .13*a + .28*b)
end

--- Hornstoss: Kopf tief, dann nach oben reissen (Hörner, Stosszähne, Geweih).
NEW.gore = function(s, w, a, b, _t, k)
	move(s, "Body", w, 0, -0.04 * a * s.hipH * k, (0.05 * a - 0.12 * b) * s.length * k)
	pitchBody(s, w, (-0.06 * a + 0.05 * b) * k)
	neck(s, w, (-0.35 * a + 0.25 * b) * k, 0.08 * b * curSide * k, 0)
	rot(s, "Head", w, (-0.35 * a + 0.55 * b) * k, 0, 0.1 * b * curSide * k)
	fronts(s, w, (-0.15 * a + 0.2 * b) * k)
	legs(s, w, (0.12 * a - 0.2 * b) * k)
	tail(s, w, (-0.05 * a + 0.1 * b) * k, 0, 0)
	jaw(s, w, 0.1 * b * k)
end

--- Krallen-Harken: ein Arm (sonst Vorderbein) der Beat-Seite holt aus und reisst quer durch.
NEW.rake = function(s, w, a, b, _t, k)
	local sideName = if curSide < 0 then "L" else "R"
	local other = if curSide < 0 then "R" else "L"
	local upper, lower = "ArmUpper" .. sideName, "ArmLower" .. sideName
	if not s.joints[upper] then
		upper, lower = "FrontUpper" .. sideName, "FrontLower" .. sideName
	end
	rot(s, upper, w, (1.25 * a - 0.45 * b) * k, 0, curSide * (0.4 * a - 0.35 * b) * k)
	rot(s, lower, w, (0.55 * a - 0.2 * b) * k, 0, 0)
	rot(s, "ArmUpper" .. other, w, 0.25 * (a + b) * k, 0, 0)
	rot(s, "Body", w, (0.05 * a - 0.08 * b) * k, curSide * (-0.18 * a + 0.26 * b) * k, curSide * 0.05 * b * k)
	move(s, "Body", w, 0, 0, (0.03 * a - 0.07 * b) * s.length * k)
	neck(s, w, 0, curSide * (-0.12 * a + 0.15 * b) * k, 0)
	jaw(s, w, 0.3 * (a + b) * k)
	tail(s, w, 0, curSide * (-0.18 * a + 0.28 * b) * k, 0)
end

--- Peitschenschwanz: Schwanz steigt, dann schnalzt er seitlich (Diplodocus, Stegosaurier).
NEW.tailWhip = function(s, w, a, b, t, k)
	local crack = b * 0.12 * sin(t * 40) * exp(-max(b - 0.6, 0) * 2)
	rot(s, "Body", w, 0, curSide * (0.18 * a - 0.3 * b) * k, 0)
	tail(s, w, (-0.45 * a + 0.12 * b) * k, curSide * (-0.5 * a + 1.25 * b) * k + crack, 0)
	wave(s, s.tail, w * b, 2, 0.35 * k, t * 18, 0.7)
	neck(s, w, 0.05 * a * k, curSide * (0.14 * a - 0.1 * b) * k, 0)
	legs(s, w, 0.05 * b * k)
	jaw(s, w, 0.15 * b * k)
end

--- Halshammer: langer Hals hebt sich und schlägt von oben herab (Sauropoden, Plesiosaurier).
NEW.neckSlam = function(s, w, a, b, _t, k)
	local P = s.P
	local na = max(P.neckAction, 0.5)
	chain(s, s.neck, w, (0.5 * a - 0.75 * b) * k * na, curSide * 0.08 * b * k, 0)
	rot(s, "Head", w, (0.2 * a - 0.35 * b) * k, 0, 0)
	pitchBody(s, w, (0.08 * a - 0.06 * b) * k)
	move(s, "Body", w, 0, 0, -0.05 * b * s.length * k)
	fronts(s, w, (0.1 * a - 0.05 * b) * k)
	jaw(s, w, P.jawRoar * 0.6 * a * k - P.jawClose * b)
	tail(s, w, 0.1 * a * k, 0, 0)
end

--- Sturzflug: Rumpf kippt nach vorn-unten, Flügel falten sich, stösst auf das Ziel und zieht hoch.
NEW.dive = function(s, w, a, b, t, k)
	local P = s.P
	local flutter = a * 0.25 * sin(t * 16)
	rot(s, "Body", w, (0.18 * a - 0.5 * b) * k, 0, 0)
	move(s, "Body", w, 0, (0.3 * a - 0.12 * b) * s.hipH * k, -0.2 * b * s.length * k)
	if s.hasWings and s.gait ~= "wingWalk" then
		local up = (0.9 * a - 0.7 * b) * k + flutter
		rot(s, "WingL", w, 0.25 * b * k, 0, -up)
		rot(s, "WingR", w, 0.25 * b * k, 0, up)
		rot(s, "WingTipL", w, 0, 0, -0.5 * up)
		rot(s, "WingTipR", w, 0, 0, 0.5 * up)
	end
	neck(s, w, (0.15 * a - 0.3 * b) * k, 0, 0)
	jaw(s, w, P.jawBite * a * k - P.jawClose * b)
	legs(s, w, (0.2 * a + 0.7 * b) * k)
	tail(s, w, (-0.1 * a + 0.1 * b) * k, 0, 0)
end

--- Würgen: der Körper legt sich in Windungen, dann schnellt der Kopf vor (Schlange).
NEW.coil = function(s, w, a, b, t, k)
	local P = s.P
	wave(s, s.bodyChain, w, 2, (0.55 * a + 0.25 * b) * k, t * 7, 1.1)
	chain(s, s.neck, w, (0.4 * a - 0.55 * b) * k * P.neckAction, curSide * 0.15 * a * k, 0)
	rot(s, "Head", w, (-0.3 * a + 0.2 * b) * k, 0, curSide * 0.15 * b * k)
	jaw(s, w, P.jawRoar * 1.1 * a * k - P.jawClose * b)
	move(s, "Body", w, 0, 0.04 * a * s.hipH * k, -0.1 * b * s.length * k)
end

--- Trampeln: Vorderbein der Beat-Seite hebt sich und stampft (Nashorn, Mammut, Hornträger).
NEW.trample = function(s, w, a, b, _t, k)
	local sideName = if curSide < 0 then "L" else "R"
	if s.hasFront then
		rot(s, "FrontUpper" .. sideName, w, (0.75 * a - 0.1 * b) * k, 0, 0)
		rot(s, "FrontLower" .. sideName, w, -0.9 * a * k, 0, 0)
		pitchBody(s, w, (0.12 * a - 0.04 * b) * k)
	else
		rot(s, "LegUpper" .. sideName, w, (0.6 * a - 0.05 * b) * k, 0, 0)
		rot(s, "LegLower" .. sideName, w, -0.9 * a * k, 0, 0)
	end
	rot(s, "Body", w, 0, 0, curSide * 0.06 * a * k)
	move(s, "Body", w, 0, -0.05 * b * s.hipH * k, -0.03 * b * s.length * k)
	neck(s, w, (0.1 * a - 0.15 * b) * k, 0, 0)
	rot(s, "Head", w, (0.1 * a - 0.2 * b) * k, 0, 0)
	jaw(s, w, 0.15 * (a + b) * k)
end

--- Weitsprung (Frosch, Känguru, Sprungjäger): ducken, abspringen, mit dem Maul voran landen.
NEW.hop = function(s, w, a, b, _t, k)
	local P = s.P
	move(s, "Body", w, 0, (-0.15 * a + 0.4 * b) * s.hipH * k, -0.2 * b * s.length * k)
	rot(s, "Body", w, (0.08 * a - 0.2 * b) * k, 0, 0)
	legs(s, w, (0.35 * a + 0.7 * b) * k)
	both(s, "LegLower", w, (-0.7 * a + 0.3 * b) * k)
	both(s, "Foot", w, (0.4 * a - 0.4 * b) * k)
	fronts(s, w, (-0.25 * a + 0.6 * b) * k)
	both(s, "ArmUpper", w, (0.6 * a + 0.3 * b) * k)
	jaw(s, w, P.jawBite * (a + b) * k - P.jawClose * b * 0.5)
	tail(s, w, (0.1 * a - 0.25 * b) * k, 0, 0)
end

--- Körperslam: aufrichten und mit dem ganzen Gewicht niederkrachen.
NEW.bodySlam = function(s, w, a, b, _t, k)
	local P = s.P
	local r = max(P.rearUp, 0.3)
	pitchBody(s, w, (0.6 * r * a - 0.15 * b) * k)
	move(s, "Body", w, 0, (0.12 * r * a - 0.1 * b) * s.hipH * k, (0.03 * a - 0.08 * b) * s.length * k)
	fronts(s, w, (0.9 * a - 0.1 * b) * k)
	both(s, "FrontLower", w, -0.6 * a * k)
	both(s, "ArmUpper", w, (1.0 * a - 0.2 * b) * k)
	neck(s, w, (-0.2 * a + 0.1 * b) * k, 0, 0)
	jaw(s, w, P.jawRoar * 0.6 * a * k)
	tail(s, w, (0.2 * a - 0.1 * b) * k, 0, 0)
end

--- Schnapper: kurzer, schneller Biss mit kleinem Ausholen.
NEW.snap = function(s, w, a, b, _t, k)
	local P = s.P
	neck(s, w, (0.08 * a - 0.18 * b) * k, curSide * 0.06 * b * k, 0)
	rot(s, "Head", w, (0.12 * a - 0.1 * b) * k, curSide * 0.08 * b * k, 0)
	jaw(s, w, P.jawBite * 1.2 * a * k - P.jawClose * b)
	move(s, "Body", w, 0, 0, (0.02 * a - 0.05 * b) * s.length * k)
	pitchBody(s, w, -0.05 * b * k)
end

--- Flossenschlag (Meerestiere): Flossen holen aus und schlagen, Rumpf rollt.
NEW.flipperSlap = function(s, w, a, b, t, k)
	finsOut(s, w, (0.6 * a - 0.5 * b) * k)
	rot(s, "FlipperBackL", w, 0, 0, (-0.3 * a + 0.25 * b) * k)
	rot(s, "FlipperBackR", w, 0, 0, (0.3 * a - 0.25 * b) * k)
	rot(s, "Body", w, (0.1 * a - 0.05 * b) * k, 0, curSide * (0.25 * b - 0.1 * a) * k)
	move(s, "Body", w, 0, 0.06 * a * s.hipH * k, -0.08 * b * s.length * k)
	tail(s, w, 0, curSide * (-0.3 * a + 0.4 * b) * k, 0)
	wave(s, s.tail, w * a, 2, 0.2 * k, t * 12, 0.8)
	jaw(s, w, 0.2 * b * k)
end

--- Seitlicher Kopfschlag (Dickschädel, Schild): Kopf holt seitlich aus und rammt quer.
NEW.headSwing = function(s, w, a, b, _t, k)
	neck(s, w, (-0.15 * a - 0.1 * b) * k, curSide * (-0.45 * a + 0.7 * b) * k, 0)
	rot(s, "Head", w, (-0.15 * a - 0.2 * b) * k, curSide * (-0.25 * a + 0.35 * b) * k, curSide * 0.12 * b * k)
	rot(s, "Body", w, 0, curSide * (-0.12 * a + 0.18 * b) * k, curSide * 0.04 * b * k)
	move(s, "Body", w, 0, -0.03 * a * s.hipH * k, (0.03 * a - 0.08 * b) * s.length * k)
	legs(s, w, (0.1 * a - 0.15 * b) * k)
	tail(s, w, 0, curSide * (0.25 * a - 0.35 * b) * k, 0)
end

--- Zangengriff (Krokodile, Spinosaurier): Maul weit auf, zuschnappen und mit dem Kopf reissen.
NEW.clamp = function(s, w, a, b, t, k)
	local P = s.P
	local tug = b * 0.25 * k * sin(t * 18)
	move(s, "Body", w, 0, 0, (0.05 * a - 0.12 * b) * s.length * k)
	neck(s, w, (0.12 * a - 0.08 * b) * k, tug * 0.6, 0)
	rot(s, "Head", w, (0.12 * a - 0.04 * b) * k, tug, curSide * 0.15 * b * k)
	jaw(s, w, P.jawRoar * 1.2 * a * k - P.jawClose * b)
	rot(s, "Body", w, 0, tug * 0.3, curSide * 0.12 * b * k)
	tail(s, w, 0, (-0.35 * a + 0.4 * b) * curSide * k, 0)
end

--- Flügelhieb: Flügel schlägt nach vorn auf das Ziel (Vögel, Flugsaurier am Boden).
NEW.wingBuffet = function(s, w, a, b, _t, k)
	local sideName = if curSide < 0 then "L" else "R"
	local sign = if curSide < 0 then -1 else 1
	if s.hasWings then
		rot(s, "Wing" .. sideName, w, (0.5 * b - 0.2 * a) * k, curSide * (0.3 * a - 0.6 * b) * k, sign * (0.9 * a - 0.2 * b) * k)
		rot(s, "WingTip" .. sideName, w, 0, 0, sign * 0.5 * a * k)
	end
	rot(s, "Body", w, (0.05 * a - 0.08 * b) * k, curSide * (-0.15 * a + 0.2 * b) * k, 0)
	move(s, "Body", w, 0, 0.05 * a * s.hipH * k, -0.06 * b * s.length * k)
	neck(s, w, (0.15 * a - 0.15 * b) * k, curSide * 0.1 * b * k, 0)
	jaw(s, w, 0.3 * (a + b) * k)
end

--- Schaufeln/Graben: Vorderbeine scharren, dann Erdbrocken nach vorn schleudern (Grabtiere, Ankylosaurier).
NEW.scoop = function(s, w, a, b, t, k)
	local dig = a * 0.4 * sin(t * 14)
	fronts(s, w, (-0.3 * a + 0.5 * b) * k + dig)
	both(s, "FrontLower", w, (-0.4 * a + 0.2 * b) * k)
	both(s, "ArmUpper", w, (-0.2 * a + 0.9 * b) * k + dig)
	pitchBody(s, w, (-0.08 * a + 0.1 * b) * k)
	neck(s, w, (-0.25 * a + 0.2 * b) * k, 0, 0)
	rot(s, "Head", w, (-0.2 * a + 0.3 * b) * k, 0, 0)
	move(s, "Body", w, 0, -0.03 * a * s.hipH * k, -0.05 * b * s.length * k)
end

--- Rammsprung: Anlauf geduckt, dann mit dem ganzen Körper voran (Körpersprung ohne Biss).
NEW.ram = function(s, w, a, b, _t, k)
	move(s, "Body", w, 0, (-0.08 * a + 0.08 * b) * s.hipH * k, (0.08 * a - 0.18 * b) * s.length * k)
	pitchBody(s, w, (-0.1 * a - 0.04 * b) * k)
	neck(s, w, -0.3 * (a + b) * k, 0, 0)
	rot(s, "Head", w, -0.3 * (a + b) * k, 0, 0)
	legs(s, w, (0.25 * a - 0.35 * b) * k)
	both(s, "LegLower", w, (-0.4 * a + 0.15 * b) * k)
	fronts(s, w, (0.2 * a - 0.25 * b) * k)
	tail(s, w, (0.1 * a - 0.15 * b) * k, 0, 0)
end

Choreo.NEW_STYLES = NEW

-------------------------------------------------------------------------------- Plan (Zeiten, Marker)
export type Beat = { move: string, at: number, side: number, power: number }
export type Plan = {
	beats: { Beat },
	length: number,
	impact: number,
	markers: { { t: number, name: string } },
}

local FOLLOW_EXTRA: { [string]: number } = {
	settle = 0,
	shake = 0.22,
	hop = 0.18,
	roar = 0.45,
	recoil = 0.12,
	stomp = 0.25,
	tailFlick = 0.15,
	proud = 0.3,
	spinBack = 0.25,
}

--[[
	Zeitplan eines Rezepts (natürliche Sekunden). clip = "Attack", "Special" oder "Super".
	superImpact = Einschlag des Super (Config.Battle.super.windupSeconds).
]]
function Choreo.plan(rec: { [string]: any }, clip: string, superImpact: number): Plan
	local tempo = clamp(tonumber(rec.tempo) or 1, 0.5, 2)
	local hits = clamp(math.floor(tonumber(rec.hits) or 1), 1, 4)
	local bubble = clip ~= "Attack"
	local first: number
	if clip == "Super" then
		first = superImpact
	elseif bubble then
		first = 0.95
	else
		local windup = clamp(tonumber(rec.windup) or 1, 0.4, 2)
		first = (0.3 + 0.07 * (windup - 1) + 0.1 * (tonumber(rec.jump) or 0) + 0.12 * (tonumber(rec.rear) or 0)
			+ (if rec.roar then 0.1 else 0)) / tempo
		first = max(first, 0.14)
	end
	local gap = (tonumber(rec.gap) or (if bubble then 0.26 else 0.2)) / (if bubble then 1 else tempo)
	gap = max(gap, 0.1)
	local moves = rec.move
	local beats: { Beat } = {}
	for i = 1, hits do
		local mv: string
		if type(moves) == "table" then
			mv = moves[((i - 1) % #moves) + 1] or "bite"
		else
			mv = if type(moves) == "string" then moves else "bite"
		end
		local side = if i % 2 == 1 then 1 else -1
		if tonumber(rec.tilt) and rec.tilt < 0 then
			side = -side
		end
		local power = if i == 1 then 1 elseif i == hits and hits > 2 then 1.15 else 0.85
		table.insert(beats, { move = mv, at = first + (i - 1) * gap, side = side, power = power })
	end
	local recover = (if bubble then 0.62 else 0.34) / (if bubble then 1 else tempo)
	recover += FOLLOW_EXTRA[rec.follow or "settle"] or 0
	local last = beats[#beats].at
	local markers = {}
	for i, beat in beats do
		table.insert(markers, { t = beat.at, name = if i == 1 then "Impact" else "Impact" .. tostring(i) })
	end
	return { beats = beats, length = last + recover, impact = first, markers = markers }
end

-------------------------------------------------------------------------------- Auswerten
--[[
	Bewegung eines Rezepts zur Clip-Zeit t mit Gewicht w und Stärke k. env = { STYLES, roarPose } aus Actions.
	clip = "Attack", "Special", "Super".
]]
function Choreo.run(env: any, s: State, rec: { [string]: any }, plan: Plan, clip: string, t: number, w: number, k: number)
	local STYLES = env.STYLES
	local beats = plan.beats
	local n = #beats
	local L = plan.length
	local bubble = clip ~= "Attack"
	local windup = clamp(tonumber(rec.windup) or 1, 0.4, 2)
	local power = clamp(tonumber(rec.power) or 1, 0.4, 2)
	local reach = clamp(tonumber(rec.reach) or 0, 0, 2)
	local tilt = math.abs(tonumber(rec.tilt) or 0)
	local twist = tonumber(rec.twist) or 0
	local firstAt = beats[1].at
	local lastAt = beats[n].at

	-- Schläge
	for i, beat in beats do
		local start = if i == 1 then 0 else beats[i - 1].at
		local span = beat.at - start
		local strike = min(span * 0.35, if bubble then 0.2 else 0.16)
		local prepEnd = beat.at - strike
		local nextAt = if i < n then beats[i + 1].at else L
		local holdEnd = beat.at + (nextAt - beat.at) * (if i == n then 0.3 else 0.4)
		local endAt = if i < n then nextAt else L
		local a = ramp(t, start, prepEnd) * (1 - ramp(t, prepEnd, beat.at)) * windup
		local b = ramp(t, prepEnd, beat.at) * (1 - ramp(t, holdEnd, endAt))
		if a > 1e-3 or b > 1e-3 then
			curSide = beat.side
			local fn = STYLES[beat.move] or STYLES.bite
			fn(s, w, a, b, t, k * beat.power * (if b > a then power else 1))
			if tilt > 0 then
				neck(s, w, 0, beat.side * tilt * b, 0)
				rot(s, "Head", w, 0, beat.side * tilt * 0.6 * b, beat.side * tilt * 0.5 * b)
			end
			if reach > 0 then
				move(s, "Body", w, 0, 0, -0.07 * reach * b * s.length * k)
				legs(s, w, -0.12 * reach * b * k)
			end
			if twist ~= 0 then
				rot(s, "Body", w, 0, 0, beat.side * twist * b * k)
			end
		end
	end

	-- Sprung zum ersten Schlag
	local jump = tonumber(rec.jump) or 0
	if jump > 0 then
		local lift = bump(t, firstAt - 0.26, firstAt + 0.06) * jump
		move(s, "Body", w, 0, 0.45 * lift * s.hipH * k, -0.06 * lift * s.length * k)
		legs(s, w, 0.35 * lift * k)
		both(s, "LegLower", w, -0.5 * lift * k)
		fronts(s, w, 0.3 * lift * k)
		tail(s, w, -0.12 * lift * k, 0, 0)
		local land = bump(t, firstAt + 0.02, firstAt + 0.2) * jump
		move(s, "Body", w, 0, -0.06 * land * s.hipH * k, 0)
	end

	-- Drehung um die Hochachse (volle Umdrehungen enden wieder in Blickrichtung)
	local spin = tonumber(rec.spin) or 0
	if spin ~= 0 then
		local r = ramp(t, firstAt - 0.2, firstAt + 0.14)
		rot(s, "Body", w, 0, spin * TWO_PI * r, 0)
	end

	-- Aufrichten vor dem ersten Schlag, Niederkrachen beim Treffer
	local rear = tonumber(rec.rear) or 0
	if rear > 0 then
		local up = ramp(t, 0, firstAt * 0.7) * (1 - ramp(t, firstAt * 0.85, firstAt))
		local slam = bump(t, firstAt - 0.04, firstAt + 0.22)
		local r = rear * max(s.P.rearUp, 0.25)
		pitchBody(s, w, (0.6 * r * up - 0.08 * slam) * k)
		move(s, "Body", w, 0, (0.12 * r * up - 0.04 * slam) * s.hipH * k, 0)
		fronts(s, w, 0.7 * rear * up * k)
		both(s, "ArmUpper", w, 0.8 * rear * up * k)
		neck(s, w, -0.2 * r * up * k, 0, 0)
	end

	-- Brüllen beim Ausholen (Bubble: während des Aufladens) und zwischen den Schlägen
	if rec.roar then
		local r = ramp(t, 0, firstAt * 0.35) * (1 - ramp(t, firstAt * 0.65, firstAt * 0.85))
		env.roarPose(s, w * 0.75, r, t)
	end
	if rec.roarMid and n >= 2 then
		local r = bump(t, firstAt + 0.04, beats[2].at - 0.04)
		env.roarPose(s, w * 0.8, r, t)
	end

	-- Bubble: Kraft sammeln (zittern, leicht ducken) während des Ausholens
	if bubble then
		local gather = ramp(t, 0, firstAt * 0.4) * (1 - ramp(t, firstAt * 0.8, firstAt))
		if gather > 0 then
			move(s, "Body", w, 0, -0.04 * gather * s.hipH, 0)
			rot(s, "Body", w, 0, 0.02 * gather * sin(t * 31), 0.02 * gather * sin(t * 37 + 1))
		end
	end

	-- Nachbewegung nach dem letzten Schlag
	local follow = rec.follow or "settle"
	if follow ~= "settle" and t > lastAt then
		local f = bump(t, lastAt + 0.04, L)
		if f > 0 then
			if follow == "shake" then
				local sh = f * 0.22 * sin(t * 28)
				neck(s, w, 0, sh, 0)
				rot(s, "Head", w, 0, sh, sh * 0.4)
			elseif follow == "hop" then
				move(s, "Body", w, 0, 0.12 * f * s.hipH * k, 0.05 * f * s.length * k)
				legs(s, w, -0.15 * f * k)
			elseif follow == "roar" then
				env.roarPose(s, w * 0.85, f, t)
			elseif follow == "recoil" then
				move(s, "Body", w, 0, 0, 0.06 * f * s.length * k)
				pitchBody(s, w, 0.08 * f * k)
				neck(s, w, 0.12 * f * k, 0, 0)
			elseif follow == "stomp" then
				local sideName = if n % 2 == 1 then "R" else "L"
				if s.hasFront then
					rot(s, "FrontUpper" .. sideName, w, 0.5 * f * k, 0, 0)
				else
					rot(s, "LegUpper" .. sideName, w, 0.45 * f * k, 0, 0)
					rot(s, "LegLower" .. sideName, w, -0.7 * f * k, 0, 0)
				end
				move(s, "Body", w, 0, -0.03 * f * s.hipH, 0)
			elseif follow == "tailFlick" then
				wave(s, s.tail, w * f, 2, 0.45 * k, t * 16, 0.8)
			elseif follow == "proud" then
				pitchBody(s, w, 0.06 * f)
				neck(s, w, 0.15 * f, 0, 0)
				rot(s, "Head", w, 0.2 * f, 0, 0)
				spread(s, w, 0.5 * f)
				finsOut(s, w, 0.3 * f)
			elseif follow == "spinBack" then
				rot(s, "Body", w, 0, -0.35 * f * k, 0)
				tail(s, w, 0, 0.5 * f * k, 0)
			end
		end
	end
end

return Choreo
