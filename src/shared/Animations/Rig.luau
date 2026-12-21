--!strict
--[[
	Animations/Rig – Gelenke eines DinoBuilder-Modells sammeln, Masse lesen, Posen schreiben.

	Ein "Rig" (State) gehört zu genau einem Modell. Die Clips (Locomotion.luau, Actions.luau) addieren
	Drehungen/Verschiebungen mit einem Gewicht in Akkumulatoren je Gelenk (rot, move, chain, wave, limb).
	init.luau setzt daraus einmal pro Takt Motor6D.Transform = CFrame.new(t × Massstab) * CFrame.Angles(r).

	Gelenk-Achsen (DinoBuilder): am Modell ausgerichtet, X rechts, Y oben, Z hinten; der Dino schaut nach -Z.
	  +X-Drehung: Bein/Arm schwingt nach vorn, Kopf/Hals hebt sich, Schwanz senkt sich, Kiefer schliesst.
	  +Y-Drehung: Schwanz nach rechts (+X), Kopf nach links (-X).
	  Z-Drehung:  linker Flügel/Flosse hoch = negativ, rechter hoch = positiv. Rumpf +Z = Oberseite nach links.
	Fehlende Gelenke werden still übersprungen. Hals- und Schwanzketten haben beliebig viele Glieder
	(Neck, Neck2.., Tail1..TailN) und werden über chain()/wave() verteilt.
]]

local Shared = script.Parent.Parent
local Config = require(script.Parent.Config)
local Profiles = require(script.Parent.Profiles)

local Rig = {}

export type Joint = {
	name: string,
	motor: Motor6D,
	rx: number,
	ry: number,
	rz: number,
	tx: number,
	ty: number,
	tz: number,
	cf: CFrame,
	zero: boolean,
}

export type State = {
	model: Model,
	plan: string,
	dinoId: string,
	P: Profiles.Profile,
	gait: string,
	scale: number,
	-- Masse in Modell-Einheiten (Studs bei Massstab 1)
	height: number,
	length: number,
	width: number,
	hipH: number,
	bodyR: number,
	tempo: number,
	joints: { [string]: Joint },
	list: { Joint },
	neck: { string },
	tail: { string },
	bodyChain: { string },
	hasHind: boolean,
	hasFront: boolean,
	hasArms: boolean,
	hasWings: boolean,
	hasFlippers: boolean,
	splayHind: number,
	splayFront: number,
	splayWing: number,
	wingsDown: boolean,
	-- Laufzeit (von init.luau/Locomotion gepflegt)
	tracks: { any },
	moveSpeed: number?,
	steer: number?, -- Kurve (rad, + = links): Hals, Kopf und Schwanz biegen sich mit (Animations.setSteer)
	walkW: number,
	walkAmp: number,
	walkPhase: number,
	flapPhase: number,
	spinTime: number?, -- Laufzeit der Dauer-Drehungen (Profil-Feld extras)
	time: number,
	seed: number,
	updateInterval: number,
	lodInterval: number,
	acc: number,
	nextLod: number,
	orphan: number,
	keep: boolean, -- true (attach): bleibt angemeldet, auch wenn gerade nichts läuft
	connections: { RBXScriptConnection },
	pos: { [string]: Vector3 }, -- Gelenk-Punkte der Ruhepose (Massstab 1), für die Fress-Haltung
	eat: { height: number, neck: number, head: number, reach: number, tip: number }?, -- gemerkte Fress-Haltung
}

-------------------------------------------------------------------------------- Gelenk-Namen
local FIXED: { [string]: boolean } = {}
for _, n in
	{
		"Body", "Head", "Jaw",
		"LegUpperL", "LegUpperR", "LegLowerL", "LegLowerR", "FootL", "FootR",
		"FrontUpperL", "FrontUpperR", "FrontLowerL", "FrontLowerR", "FrontFootL", "FrontFootR",
		"ArmUpperL", "ArmUpperR", "ArmLowerL", "ArmLowerR", "HandL", "HandR",
		"WingL", "WingR", "WingTipL", "WingTipR",
		"FlipperFrontL", "FlipperFrontR", "FlipperBackL", "FlipperBackR",
	}
do
	FIXED[n] = true
end

--- Index in einer Kette: "Neck" = 1, "Neck3" = 3, "Tail2" = 2. nil = gehört nicht zur Kette.
local function chainIndex(name: string, prefix: string): number?
	if name == prefix and prefix == "Neck" then
		return 1
	end
	local digits = string.match(name, "^" .. prefix .. "(%d+)$")
	if digits then
		return tonumber(digits)
	end
	return nil
end

--- true, wenn der Motor6D-Name ein Dino-Gelenk ist (fremde Motoren, z.B. Zubehör, bleiben unberührt).
function Rig.isAnimJoint(name: string): boolean
	return FIXED[name] == true or chainIndex(name, "Neck") ~= nil or chainIndex(name, "Tail") ~= nil
end

-------------------------------------------------------------------------------- Modell-Daten
local modelDataLoaded = false
local modelData: any = nil
local function getModelData(): any
	if not modelDataLoaded then
		modelDataLoaded = true
		local m = Shared:FindFirstChild("ModelData")
		if m and m:IsA("ModuleScript") then
			local ok, result = pcall(require, m)
			if ok then
				modelData = result
			end
		end
	end
	return modelData
end

function Rig.readScale(model: Model): number
	local attr = model:GetAttribute("Scale")
	if type(attr) == "number" and attr > 0 then
		return attr
	end
	local ok, value = pcall(function()
		return model:GetScale()
	end)
	if ok and type(value) == "number" and value > 0 then
		return value
	end
	return 1
end

-- Gelenk-Positionen (Modell-Raum, Massstab 1) und Grösse. Erst aus Shared.ModelData, sonst aus den Motoren.
local function geometry(model: Model, motors: { [string]: Motor6D }, scale: number): ({ [string]: Vector3 }, Vector3)
	local pos: { [string]: Vector3 } = {}
	local md = getModelData()
	local id = model:GetAttribute("ModelId")
	if type(id) ~= "string" then
		id = model:GetAttribute("DinoId")
	end
	if md and type(id) == "string" and type(md.get) == "function" then
		local ok, def = pcall(md.get, id)
		if ok and type(def) == "table" and type(def.joints) == "table" and type(def.size) == "table" then
			for _, row in def.joints do
				pos[row[1]] = Vector3.new(row[3], row[4], row[5])
			end
			return pos, Vector3.new(def.size[1], def.size[2], def.size[3])
		end
	end
	-- Rückfall: aus den Gelenken rechnen (Pose beim Anhängen gilt als Ruhepose)
	local pivot = model:GetPivot()
	for name, motor in motors do
		local p0 = motor.Part0
		if p0 then
			pos[name] = pivot:PointToObjectSpace((p0.CFrame * motor.C0).Position) / scale
		end
	end
	local okSize, ext = pcall(function()
		return model:GetExtentsSize()
	end)
	local size = if okSize then (ext :: Vector3) / scale else Vector3.new(3, 5.5, 12)
	return pos, size
end

-- 0 = Glied hängt senkrecht (Schwung um X), 1 = Glied steht seitlich ab (Schwung um Y, Heben um Z).
local function splayOf(pos: { [string]: Vector3 }, a: string, b: string): number
	local pa, pb = pos[a], pos[b]
	if not pa or not pb then
		return 0
	end
	local d = pb - pa
	local m = d.Magnitude
	if m < 1e-3 then
		return 0
	end
	return math.clamp((math.abs(d.X) / m - 0.35) / 0.45, 0, 1)
end

-------------------------------------------------------------------------------- Gangart
local NEEDS: { [string]: (State) -> boolean } = {
	biped = function(s)
		return s.hasHind
	end,
	quad = function(s)
		return s.hasHind and s.hasFront
	end,
	sprawl = function(s)
		return s.hasHind
	end,
	knuckle = function(s)
		return s.hasHind and s.hasArms
	end,
	hop = function(s)
		return s.hasHind
	end,
	fly = function(s)
		return s.hasWings
	end,
	wingWalk = function(s)
		return s.hasWings and s.hasHind
	end,
	swim = function(_s)
		return true
	end,
	flipperWalk = function(s)
		return s.hasFlippers
	end,
	slither = function(s)
		return #s.bodyChain >= 3
	end,
}

local function autoGait(s: State): string
	local P = s.P
	if s.hasFlippers and not s.hasHind then
		return "swim"
	end
	if s.hasWings and (P.airborne or not s.hasHind) then
		return "fly"
	end
	if s.hasHind and s.hasFront and not P.frontAsArms then
		return if s.splayHind > 0.5 then "sprawl" else "quad"
	end
	if s.hasHind then
		return "biped"
	end
	if #s.bodyChain >= 3 then
		return "slither"
	end
	return "none"
end

local function resolveGait(s: State): string
	local g = s.P.gait
	if type(g) == "string" and g ~= "auto" then
		local check = NEEDS[g]
		if check and check(s) then
			return g
		end
	end
	return autoGait(s)
end

-------------------------------------------------------------------------------- Aufbau
--- Tempo-Faktor aus der echten Höhe (grosse Tiere langsamer).
function Rig.updateScale(s: State)
	s.scale = Rig.readScale(s.model)
	local h = math.max(s.height * s.scale, 0.1)
	s.tempo = math.clamp((h / Config.referenceHeight) ^ -Config.tempoExponent, Config.tempoMin, Config.tempoMax)
end

--- Baut den Rig-Zustand. nil, wenn das Modell keine Dino-Gelenke hat (DinoBuilder animated = false).
--- opts.bodyPlan / opts.profile überschreiben Bauplan bzw. Profil-Werte.
function Rig.build(model: Model, opts: { [string]: any }?): State?
	local motors: { [string]: Motor6D } = {}
	local any = false
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and Rig.isAnimJoint(d.Name) then
			motors[d.Name] = d
			any = true
		end
	end
	if not any then
		return nil
	end

	local planAttr = model:GetAttribute("BodyPlan")
	local plan: string = if opts and type(opts.bodyPlan) == "string"
		then opts.bodyPlan
		elseif type(planAttr) == "string" then planAttr
		else "Other"
	local idAttr = model:GetAttribute("DinoId")
	local dinoId: string = if type(idAttr) == "string" then idAttr else model.Name
	local modelIdAttr = model:GetAttribute("ModelId")
	local modelId: string? = if type(modelIdAttr) == "string" then modelIdAttr else nil
	local P = Profiles.resolve(plan, dinoId, modelId, if opts then opts.profile else nil)
	-- 21.12.2026: Zusatzgelenke der Drachen (Profil-Feld extras, z.B. zweite Köpfe, Zusatzflügel, Monde)
	if P.extras then
		local wanted: { [string]: boolean } = {}
		for _, e in P.extras do
			wanted[e[1]] = true
		end
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") and wanted[d.Name] and motors[d.Name] == nil then
				motors[d.Name] = d
			end
		end
	end

	local scale = Rig.readScale(model)
	local pos, size = geometry(model, motors, scale)

	local joints: { [string]: Joint } = {}
	local list: { Joint } = {}
	for name, motor in motors do
		local j: Joint = {
			name = name,
			motor = motor,
			rx = 0,
			ry = 0,
			rz = 0,
			tx = 0,
			ty = 0,
			tz = 0,
			cf = CFrame.identity,
			zero = false, -- erster apply() setzt sicher auf die Ruhepose zurück
		}
		joints[name] = j
		table.insert(list, j)
	end

	local neckIdx: { { name: string, i: number } } = {}
	local tailIdx: { { name: string, i: number } } = {}
	for name in motors do
		local n = chainIndex(name, "Neck")
		if n then
			table.insert(neckIdx, { name = name, i = n })
		end
		local t = chainIndex(name, "Tail")
		if t then
			table.insert(tailIdx, { name = name, i = t })
		end
	end
	local byIndex = function(a: { name: string, i: number }, b: { name: string, i: number }): boolean
		return a.i < b.i
	end
	table.sort(neckIdx, byIndex)
	table.sort(tailIdx, byIndex)
	local neck: { string } = {}
	for _, e in neckIdx do
		table.insert(neck, e.name)
	end
	local tail: { string } = {}
	for _, e in tailIdx do
		table.insert(tail, e.name)
	end
	local bodyChain: { string } = {}
	if joints.Body then
		table.insert(bodyChain, "Body")
	end
	for _, n in tail do
		table.insert(bodyChain, n)
	end

	local hip = pos.LegUpperL or pos.LegUpperR or pos.Body
	local hipH = if hip then hip.Y else size.Y * 0.4
	hipH = math.max(hipH, 0.2)
	local width, height, length = size.X, size.Y, size.Z

	local wingsDown = false
	if pos.WingL and pos.WingTipL then
		local d = pos.WingTipL - pos.WingL
		wingsDown = d.Magnitude > 1e-3 and d.Y < -0.5 * d.Magnitude
	end

	local s: State = {
		model = model,
		plan = plan,
		dinoId = dinoId,
		P = P,
		gait = "none",
		scale = scale,
		height = height,
		length = length,
		width = width,
		hipH = hipH,
		-- grober Rumpf-Radius: wie tief der Rumpf bei K.O. sinkt (STUDIO-TEST)
		bodyR = math.clamp(math.min(width, height) * 0.25, 0.15 * hipH, 0.6 * hipH),
		tempo = 1,
		joints = joints,
		list = list,
		neck = neck,
		tail = tail,
		bodyChain = bodyChain,
		hasHind = joints.LegUpperL ~= nil or joints.LegUpperR ~= nil,
		hasFront = joints.FrontUpperL ~= nil or joints.FrontUpperR ~= nil,
		hasArms = joints.ArmUpperL ~= nil or joints.ArmUpperR ~= nil,
		hasWings = joints.WingL ~= nil or joints.WingR ~= nil,
		hasFlippers = joints.FlipperFrontL ~= nil
			or joints.FlipperFrontR ~= nil
			or joints.FlipperBackL ~= nil
			or joints.FlipperBackR ~= nil,
		splayHind = splayOf(pos, "LegUpperL", "LegLowerL"),
		splayFront = splayOf(pos, "FrontUpperL", "FrontLowerL"),
		splayWing = splayOf(pos, "WingL", "WingTipL"),
		wingsDown = wingsDown,
		tracks = {},
		moveSpeed = nil,
		walkW = 0,
		walkAmp = 1,
		walkPhase = math.random() * math.pi * 2,
		flapPhase = math.random() * math.pi * 2,
		time = math.random() * 20,
		seed = math.random() * 10,
		updateInterval = 0,
		lodInterval = 0,
		acc = 0,
		nextLod = 0,
		orphan = 0,
		keep = false,
		connections = {},
		pos = pos,
		eat = nil,
	}
	s.gait = resolveGait(s)
	Rig.updateScale(s)
	return s
end

-------------------------------------------------------------------------------- Posen-Helfer
--- Drehung (Radiant) mit Gewicht w addieren.
function Rig.rot(s: State, name: string, w: number, x: number, y: number, z: number)
	local e = s.joints[name]
	if e then
		e.rx += x * w
		e.ry += y * w
		e.rz += z * w
	end
end

--- Verschiebung in Modell-Einheiten (Massstab 1) addieren; apply() multipliziert mit dem Massstab.
function Rig.move(s: State, name: string, w: number, x: number, y: number, z: number)
	local e = s.joints[name]
	if e then
		e.tx += x * w
		e.ty += y * w
		e.tz += z * w
	end
end

--- Gesamt-Drehung gleichmässig auf eine Kette verteilen (Neck.., Tail..).
function Rig.chain(s: State, names: { string }, w: number, x: number, y: number, z: number)
	local n = #names
	if n == 0 then
		return
	end
	local f = w / n
	for _, name in names do
		local e = s.joints[name]
		if e then
			e.rx += x * f
			e.ry += y * f
			e.rz += z * f
		end
	end
end

--- Laufende Welle entlang einer Kette (axis 1 = X, 2 = Y, 3 = Z). Hintere Glieder schwingen stärker.
function Rig.wave(s: State, names: { string }, w: number, axis: number, amp: number, phase: number, lag: number)
	local n = #names
	if n == 0 or amp == 0 then
		return
	end
	local norm = 1 / math.sqrt(n)
	local span = math.max(n - 1, 1)
	for i, name in names do
		local e = s.joints[name]
		if e then
			local g = (0.6 + 0.8 * (i - 1) / span) * norm
			local v = amp * g * math.sin(phase - (i - 1) * lag) * w
			if axis == 1 then
				e.rx += v
			elseif axis == 2 then
				e.ry += v
			else
				e.rz += v
			end
		end
	end
end

--- Glied schwingen: swing > 0 = nach vorn, lift > 0 = anheben (nur bei abgespreizten Gliedern),
--- splay 0..1 (0 senkrecht, 1 seitlich), side -1 = links, +1 = rechts.
function Rig.limb(s: State, name: string, w: number, swing: number, lift: number, splay: number, side: number)
	local e = s.joints[name]
	if e then
		local up = 1 - splay
		e.rx += swing * up * w
		e.ry += swing * splay * side * w
		e.rz += lift * splay * side * w
	end
end

-------------------------------------------------------------------------------- Schreiben
function Rig.clear(s: State)
	for _, e in s.list do
		e.rx = 0
		e.ry = 0
		e.rz = 0
		e.tx = 0
		e.ty = 0
		e.tz = 0
	end
end

local EPS = 1e-5

--- Akkumulatoren -> Motor6D.Transform. Gelenke ohne Ausschlag werden nur einmal auf Ruhe gesetzt.
function Rig.apply(s: State)
	local sc = s.scale
	for _, e in s.list do
		local rx, ry, rz, tx, ty, tz = e.rx, e.ry, e.rz, e.tx, e.ty, e.tz
		if
			math.abs(rx) < EPS
			and math.abs(ry) < EPS
			and math.abs(rz) < EPS
			and math.abs(tx) < EPS
			and math.abs(ty) < EPS
			and math.abs(tz) < EPS
		then
			if not e.zero then
				e.zero = true
				e.cf = CFrame.identity
				e.motor.Transform = CFrame.identity
			end
		else
			e.zero = false
			local cf = CFrame.fromEulerAnglesXYZ(rx, ry, rz)
			if tx ~= 0 or ty ~= 0 or tz ~= 0 then
				cf = CFrame.new(tx * sc, ty * sc, tz * sc) * cf
			end
			e.cf = cf
			e.motor.Transform = cf
		end
	end
end

--- Letzte Pose erneut schreiben (LOD-Frames ohne Neuberechnung, siehe Config.reapplyOnSkippedFrames).
function Rig.reapply(s: State)
	for _, e in s.list do
		if not e.zero then
			e.motor.Transform = e.cf
		end
	end
end

--- Alle Gelenke auf die Ruhepose (Modell-Daten) zurücksetzen.
function Rig.reset(s: State)
	for _, e in s.list do
		e.rx, e.ry, e.rz, e.tx, e.ty, e.tz = 0, 0, 0, 0, 0, 0
		e.zero = true
		e.cf = CFrame.identity
		e.motor.Transform = CFrame.identity
	end
end

return Rig
