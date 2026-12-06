--!strict
--[[
	ProceduralAnim – einfache prozedurale Lauf-/Steh-Bewegung für Begleiter (Platzhalter).

	Dreht die Motor6D-Gelenke (Motor6D.Transform) der DinoBuilder-Modelle: Beine, Knie, Füsse,
	Arme, Schwanz, Hals/Kopf, Flügel, Flossen. Gelenk-Namen: docs/modelle.md Abschnitt 6.
	Fehlt ein Gelenk (je nach Bauplan), wird es übersprungen.

	AUSTAUSCHBARE SCHNITTSTELLE (AnimProvider). Agent 34 ersetzt diese Datei später durch echte
	Animationen (Animator-Tracks) mit denselben vier Funktionen:

	    attach(model, info)   -- Modell wurde neu im Spiel; info = Grösse, Bauplan
	    detach(model)         -- Modell geht zurück in den Pool/wird zerstört: Pose zurücksetzen
	    play(model, name)     -- "Walk" oder "Idle"
	    step(model, dt, speed)-- optional, jede Aktualisierung (nur für prozedurale Provider);
	                             speed = Studs pro Sekunde. Echte Animationen brauchen kein step.

	Umschalten im Controller: CompanionController.setAnimProvider(provider).

	Gelenk-Achsen (X rechts, Y oben, Z hinten; Dino schaut nach -Z):
	  Drehung um X = Beine/Kopf nicken (positiv = Fuss nach vorn), um Y = Schwanz wedeln,
	  um Z = Flügel/Flossen schlagen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DinoBuilder: any =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)

export type AnimInfo = {
	length: number, -- Studs, nach Skalierung
	height: number,
	scale: number,
	bodyPlan: string,
}

export type AnimProvider = {
	attach: (model: Model, info: AnimInfo) -> (),
	detach: (model: Model) -> (),
	play: (model: Model, name: string) -> (),
	step: ((model: Model, dt: number, speed: number) -> ())?,
}

type Rig = {
	joints: { [string]: Motor6D },
	plan: string,
	cycleDistance: number, -- Studs pro vollen Schrittzyklus
	phase: number, -- Schrittphase 0..2π
	flapPhase: number,
	time: number,
	mode: string, -- "Walk" | "Idle"
	walk: number, -- 0..1 weich zwischen Idle und Walk
}

local TWO_PI = math.pi * 2
local MAX_STEP_HZ = 3.2

-- Amplituden (Radiant)
local HIND_SWING = 0.55
local HIND_KNEE = 0.8
local FRONT_SWING = 0.45
local FRONT_KNEE = 0.6
local ARM_SWING = 0.25

local TAIL_NAMES = { "Tail1", "Tail2", "Tail3", "Tail4" }
local NECK_NAMES = { "Neck", "Neck2", "Neck3", "Neck4" }

local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any

local ProceduralAnim = {}

local function pose(rig: Rig, name: string, rx: number, ry: number, rz: number)
	local joint = rig.joints[name]
	if joint ~= nil then
		joint.Transform = CFrame.Angles(rx, ry, rz)
	end
end

function ProceduralAnim.attach(model: Model, info: AnimInfo)
	local existing = rigs[model]
	local joints: { [string]: Motor6D }
	if existing ~= nil then
		joints = existing.joints
	else
		joints = DinoBuilder.getJoints(model)
	end
	rigs[model] = {
		joints = joints,
		plan = info.bodyPlan,
		cycleDistance = math.max(info.height * 2.2, 0.6),
		-- Zufällige Startphase, damit Begleiter nicht im Gleichschritt laufen
		phase = if existing then existing.phase else math.random() * TWO_PI,
		flapPhase = if existing then existing.flapPhase else math.random() * TWO_PI,
		time = if existing then existing.time else math.random() * 10,
		mode = if existing then existing.mode else "Idle",
		walk = if existing then existing.walk else 0,
	}
end

function ProceduralAnim.detach(model: Model)
	local rig = rigs[model]
	if rig == nil then
		return
	end
	for _, joint in rig.joints do
		joint.Transform = CFrame.identity
	end
	rigs[model] = nil
end

function ProceduralAnim.play(model: Model, name: string)
	local rig = rigs[model]
	if rig == nil then
		return
	end
	rig.mode = if name == "Walk" then "Walk" else "Idle"
end

function ProceduralAnim.step(model: Model, dt: number, speed: number)
	local rig = rigs[model]
	if rig == nil then
		return
	end
	rig.time += dt
	local target = if rig.mode == "Walk" then 1 else 0
	rig.walk += (target - rig.walk) * (1 - math.exp(-8 * dt))
	local w = rig.walk
	local freq = math.min(speed / rig.cycleDistance, MAX_STEP_HZ)
	rig.phase = (rig.phase + dt * freq * TWO_PI) % TWO_PI

	local p = rig.phase
	local t = rig.time
	local s = math.sin(p) * w
	local c = math.cos(p) * w

	-- Hinterbeine (Zweibeiner und Vierbeiner). Links = +s, rechts = -s.
	-- Knie knickt ein, solange das Bein nach vorn schwingt; Fuss gleicht aus.
	local thighL = HIND_SWING * s
	local thighR = -HIND_SWING * s
	local kneeL = -HIND_KNEE * math.max(0, c)
	local kneeR = -HIND_KNEE * math.max(0, -c)
	pose(rig, "LegUpperL", thighL, 0, 0)
	pose(rig, "LegUpperR", thighR, 0, 0)
	pose(rig, "LegLowerL", kneeL, 0, 0)
	pose(rig, "LegLowerR", kneeR, 0, 0)
	pose(rig, "FootL", -(thighL + kneeL) * 0.8, 0, 0)
	pose(rig, "FootR", -(thighR + kneeR) * 0.8, 0, 0)

	-- Vorderbeine im Kreuzgang (links vorne mit rechts hinten)
	local frontL = -FRONT_SWING * s
	local frontR = FRONT_SWING * s
	local elbowL = -FRONT_KNEE * math.max(0, -c)
	local elbowR = -FRONT_KNEE * math.max(0, c)
	pose(rig, "FrontUpperL", frontL, 0, 0)
	pose(rig, "FrontUpperR", frontR, 0, 0)
	pose(rig, "FrontLowerL", elbowL, 0, 0)
	pose(rig, "FrontLowerR", elbowR, 0, 0)
	pose(rig, "FrontFootL", -(frontL + elbowL) * 0.8, 0, 0)
	pose(rig, "FrontFootR", -(frontR + elbowR) * 0.8, 0, 0)

	-- Arme (Zweibeiner): kleiner Gegenschwung
	pose(rig, "ArmUpperL", -ARM_SWING * s, 0, 0)
	pose(rig, "ArmUpperR", ARM_SWING * s, 0, 0)

	-- Rumpf: leichtes Wiegen
	pose(rig, "Body", 0.02 * math.sin(2 * p) * w, 0.06 * c, 0.05 * s)

	-- Hals und Kopf: nicken im Lauf, atmen im Stand
	local breathe = 0.02 * math.sin(t * 1.7) * (1 - w)
	local nod = 0.06 * math.sin(2 * p) * w
	for i, name in NECK_NAMES do
		pose(rig, name, -nod * 0.5 + breathe * 0.5 / i, 0, 0)
	end
	pose(rig, "Head", nod + breathe, 0, 0)

	-- Schwanz: im Stand langsames Pendeln, im Lauf im Takt der Schritte
	for i, name in TAIL_NAMES do
		local idleWag = 0.10 * math.sin(t * 1.4 - i * 0.7) * (1 - w)
		local walkWag = 0.20 * math.sin(p - i * 0.8) * w
		pose(rig, name, 0.03 * math.sin(2 * p - i * 0.5) * w, idleWag + walkWag, 0)
	end

	-- Flügel (Flugsaurier, gefiederte Flieger): Schlagen, im Lauf schneller
	local plan = rig.plan
	if plan == "Pterosaur" or plan == "Avian" then
		local flapHz = 1.2 + 4.8 * w
		rig.flapPhase = (rig.flapPhase + dt * flapHz * TWO_PI) % TWO_PI
		local amp = 0.25 + 0.45 * w
		local flap = amp * math.sin(rig.flapPhase)
		local tip = amp * 0.6 * math.sin(rig.flapPhase - 0.9)
		pose(rig, "WingL", 0, 0, -flap)
		pose(rig, "WingR", 0, 0, flap)
		pose(rig, "WingTipL", 0, 0, -tip)
		pose(rig, "WingTipR", 0, 0, tip)
	elseif plan == "MarineReptile" then
		-- Flossen paddeln
		local paddle = 0.4 * math.sin(p * w + t * 1.5 * (1 - w))
		pose(rig, "FlipperFrontL", 0, 0, -paddle)
		pose(rig, "FlipperFrontR", 0, 0, paddle)
		pose(rig, "FlipperBackL", 0, 0, paddle * 0.7)
		pose(rig, "FlipperBackR", 0, 0, -paddle * 0.7)
	end
end

return ProceduralAnim :: AnimProvider
