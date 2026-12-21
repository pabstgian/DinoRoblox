--!strict
--[[
	Shared.Animations – prozedurale Dino-Animationen über Motor6D.Transform (Agent 34).

	Keine Animation-Assets nötig: jede Animation ist eine Formel, die die Gelenke der DinoBuilder-Modelle
	(docs/modelle.md Abschnitt 6) relativ zur Ruhepose dreht. Welche Bewegung ein Dino macht, hängt vom
	Bauplan (Modell-Attribut "BodyPlan") und von Sonderfällen je Dino-Id ab (Profiles.luau).
	Läuft auf dem Client (Transform wird nicht repliziert). Doku: docs/systeme/Animations.md.

	    local Animations = require(ReplicatedStorage.Shared.Animations)
	    Animations.play(model, "Idle")                          -- Schleife, Grundhaltung
	    Animations.play(model, "Walk", { moveSpeed = 12 })      -- Schleife, blendet Idle aus
	    local track = Animations.play(model, "Attack", {
	        impactTime = 0.5,                                   -- Treffer genau nach 0.5 s
	        onMarker = function(marker) if marker == "Impact" then zeigeSchaden() end end,
	    })
	    Animations.play(model, "KO")                            -- hält die Endpose, bis stop()
	    Animations.stop(model, "KO")                            -- eine Animation ausblenden
	    Animations.stop(model)                                  -- alles sofort aus, Pose zurück, Eintrag weg

	Namen: Idle, Walk (Grund-Schleifen, schliessen sich gegenseitig aus) und Attack, Special, Super, Hit, KO,
	Victory, Roar (Einmal-Animationen, liegen additiv darüber und dämpfen die Grund-Schleife).

	Ein einziger Takt-Treiber (Config.driverEvent) rechnet alle Modelle; er startet beim ersten play() und
	stoppt, wenn kein Modell mehr animiert wird. Modelle werden beim Destroy automatisch abgemeldet.
	In einem ViewportFrame muss das Modell in einem WorldModel liegen, sonst bewegen sich die Gelenke nicht.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(script:WaitForChild("Config") :: ModuleScript)
local Profiles = require(script:WaitForChild("Profiles") :: ModuleScript)
local Rig = require(script:WaitForChild("Rig") :: ModuleScript)
local Locomotion = require(script:WaitForChild("Locomotion") :: ModuleScript)
local Actions = require(script:WaitForChild("Actions") :: ModuleScript)
-- Angriffs-Labor 14.12.2026: gemeinsame Uhr (Zeitlupe/Pause im Labor, im Spiel immer Tempo 1)
local Clock = require(script:WaitForChild("Clock") :: ModuleScript)
-- 19.12.2026: Modelle ausserhalb des Kamerabilds nicht rechnen (nur Idle/Walk)
local ViewCull = require((script.Parent :: Instance):WaitForChild("Modules"):WaitForChild("ViewCull") :: ModuleScript)

type State = Rig.State

export type PlayOptions = {
	speed: number?, -- Wiedergabe-Tempo (1 = normal)
	intensity: number?, -- Stärke der Bewegung (1 = normal)
	duration: number?, -- Einmal-Animation auf diese Länge (s) strecken
	impactTime: number?, -- Attack/Special/Super: Treffer genau nach so vielen Sekunden
	loop: boolean?, -- Einmal-Animation wiederholen
	hold: boolean?, -- Endpose halten (Standard: nur KO)
	fadeIn: number?,
	fadeOut: number?,
	moveSpeed: number?, -- Walk: Laufgeschwindigkeit in Studs/s (bestimmt die Schrittfrequenz)
	style: string?, -- Victory: ID aus Config.Battle.victoryAnimations
	side: number?, -- Hit/KO: -1 links, +1 rechts (Richtung des Wegknickens / Umfallens)
	onMarker: ((marker: string) -> ())?,
	onEnded: (() -> ())?,
	-- nur beim ersten play/attach eines Modells:
	foodHeight: number?, -- Eat: Höhe des Futters über dem Boden (Studs)
	bodyPlan: string?, -- Bauplan statt Attribut "BodyPlan"
	profile: { [string]: any }?, -- einzelne Profil-Werte überschreiben (siehe Profiles.luau)
}

export type Track = {
	name: string,
	kind: string,
	fn: (State, any, number, number) -> (),
	opts: PlayOptions,
	realTime: number,
	t: number,
	length: number,
	impact: number?,
	impactReal: number?,
	speed: number,
	weight: number,
	target: number,
	fadeIn: number,
	fadeOut: number,
	loop: boolean,
	hold: boolean,
	suppress: number,
	amp: number,
	style: string?,
	side: number,
	markers: { { t: number, name: string, fired: boolean } },
	loopMarkers: { start: number, period: number, list: { { t: number, name: string } } }?,
	ended: boolean,
	-- öffentlich lesbar
	duration: number, -- echte Länge in Sekunden (Schleifen: eine Runde)
	impactTime: number?, -- echter Treffer-Zeitpunkt in Sekunden
}

local Animations = {}

Animations.Config = Config
Animations.Profiles = Profiles
Animations.Actions = Actions
Animations.NAMES = { "Idle", "Walk", "Attack", "Special", "Super", "Hit", "KO", "Victory", "Roar" }

type ClipDef = { kind: string, fn: (State, any, number, number) -> () }

local CLIPS: { [string]: ClipDef } = {
	Idle = { kind = "base", fn = Locomotion.idle },
	Walk = { kind = "base", fn = Locomotion.walk },
	Eat = { kind = "base", fn = Locomotion.eat }, -- 21.12.2026: Kopf am Boden, leichtes Kauen (Park)
	Attack = { kind = "action", fn = Actions.attack },
	Special = { kind = "action", fn = Actions.special },
	Super = { kind = "action", fn = Actions.super },
	Hit = { kind = "action", fn = Actions.hit },
	KO = { kind = "action", fn = Actions.ko },
	Roar = { kind = "action", fn = Actions.roar },
	Victory = { kind = "action", fn = Actions.victory },
}

-------------------------------------------------------------------------------- Zustand
local rigs: { [Model]: State } = {}
local rigCount = 0
local noJoints: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local connection: RBXScriptConnection? = nil
local removeList: { Model } = {}
-- Hit-Stop: Modell steht bis zu dieser Uhrzeit still (Clock.now())
local holds: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, text: string)
	if Config.warn and not warned[key] then
		warned[key] = true
		warn("[Animations] " .. text)
	end
end

-- Modelle in Workspace (von updateLod gepflegt); nur bei ihnen gilt der Sicht-Test, nie in ViewportFrames
local inWorld: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

--- true: steht in der Welt, spielt nur Idle/Walk und liegt ganz ausserhalb des Bildes. Angriffe, Treffer und K.O.
--- rechnen immer weiter (Marker steuern Schaden und Effekte).
local function isHidden(model: Model, s: State): boolean
	if not inWorld[model] or #s.tracks == 0 then
		return false
	end
	for _, tr: Track in s.tracks do
		if tr.kind ~= "base" then
			return false
		end
	end
	return not ViewCull.isVisible(model:GetPivot().Position, ViewCull.radiusOf(model))
end

--- Handy-Modus (20.12.2026): Mindestabstand zwischen zwei Posen für Modelle, die nur stehen oder gehen. Angriffe,
--- Treffer und K.O. rechnen weiter jedes Bild.
local PHONE_NEAR_DISTANCE = 45
local phoneIntervals: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function phoneInterval(model: Model, s: State): number
	local interval = phoneIntervals[model]
	if interval == nil then
		return 0
	end
	for _, tr: Track in s.tracks do
		if tr.kind ~= "base" then
			return 0
		end
	end
	return interval
end

-------------------------------------------------------------------------------- Spuren
local function emit(tr: Track, marker: string)
	local cb = tr.opts.onMarker
	if cb then
		-- verzögert: Fehler oder stop()/play() im Rückruf stören den laufenden Takt nicht
		task.defer(cb, marker)
	end
end

local function naturalTime(tr: Track): number
	local rt = tr.realTime
	local ir, ni = tr.impactReal, tr.impact
	if ir and ni then
		if rt <= ir then
			return rt * ni / ir
		end
		return ni + (rt - ir) * tr.speed
	end
	return rt * tr.speed
end

local function fireMarkers(tr: Track, prev: number, now: number)
	for _, m in tr.markers do
		if not m.fired and now >= m.t then
			m.fired = true
			emit(tr, m.name)
		end
	end
	local lm = tr.loopMarkers
	if lm then
		for _, m in lm.list do
			local first = lm.start + m.t
			if now >= first then
				local k = math.floor((now - first) / lm.period)
				local at = first + k * lm.period
				if at > prev then
					emit(tr, m.name)
				end
			end
		end
	end
end

local function advanceTracks(s: State, dt: number)
	local tracks = s.tracks
	local i = 1
	while i <= #tracks do
		local tr: Track = tracks[i]
		if tr.weight < tr.target then
			tr.weight = math.min(tr.target, tr.weight + dt / math.max(tr.fadeIn, 1e-3))
		elseif tr.weight > tr.target then
			tr.weight = math.max(tr.target, tr.weight - dt / math.max(tr.fadeOut, 1e-3))
		end
		local prev = tr.t
		tr.realTime += dt
		tr.t = naturalTime(tr)
		if not tr.loop and tr.t >= tr.length then
			tr.t = tr.length
		end
		fireMarkers(tr, prev, tr.t)
		if not tr.loop and tr.t >= tr.length and not tr.ended then
			tr.ended = true
			local cb = tr.opts.onEnded
			if cb then
				task.defer(cb)
			end
			if not tr.hold then
				-- Kurven enden in der Ruhepose; Ausblenden fängt Abbrüche weich ab
				tr.target = 0
			end
		end
		if tr.target <= 0 and tr.weight <= 0 then
			table.remove(tracks, i)
		else
			i += 1
		end
	end
end

local function evaluate(s: State, dt: number)
	advanceTracks(s, dt)
	local walkW = 0
	local baseFactor = 1
	for _, tr: Track in s.tracks do
		if tr.name == "Walk" then
			walkW += tr.weight
		end
		if tr.kind == "action" then
			baseFactor *= 1 - tr.weight * tr.suppress
		end
	end
	s.walkW = math.min(walkW, 1)
	Locomotion.advance(s, dt)
	Rig.clear(s)
	for _, tr: Track in s.tracks do
		local w = tr.weight
		if tr.kind == "base" then
			w *= baseFactor
		end
		if w > 1e-3 then
			tr.fn(s, tr, tr.t, w)
		end
	end
	if s.P.extras then
		Locomotion.extras(s, dt, baseFactor) -- Zusatzgelenke der Drachen (21.12.2026)
	end
	if s.steer ~= nil then
		Locomotion.steer(s)
	end
	Rig.apply(s)
end

-------------------------------------------------------------------------------- Treiber
local function removeRig(model: Model)
	local s = rigs[model]
	if not s then
		return
	end
	rigs[model] = nil
	rigCount -= 1
	for _, c in s.connections do
		c:Disconnect()
	end
	table.clear(s.connections)
	table.clear(s.tracks)
	pcall(Rig.reset, s)
	if rigCount <= 0 then
		rigCount = 0
		local conn = connection
		if conn then
			conn:Disconnect()
			connection = nil
		end
	end
end

local function updateLod(s: State, now: number)
	local lod = Config.lod
	s.nextLod = now + lod.checkInterval + math.random() * 0.1
	if not lod.enabled then
		s.lodInterval = 0
		return
	end
	local model = s.model
	local camera = Workspace.CurrentCamera
	if camera == nil or not model:IsDescendantOf(Workspace) then
		s.lodInterval = 0 -- z.B. ViewportFrame/WorldModel: immer volle Rate
		inWorld[model] = nil
		return
	end
	inWorld[model] = if RunService:IsClient() then true else nil
	local d = (camera.CFrame.Position - model:GetPivot().Position).Magnitude
	phoneIntervals[model] = if ViewCull.isPhone() then (if d > PHONE_NEAR_DISTANCE then 1 / 16 else 1 / 31) else nil
	if d > lod.farDistance then
		s.lodInterval = lod.farInterval
	elseif d > lod.midDistance then
		s.lodInterval = lod.midInterval
	else
		s.lodInterval = 0
	end
end

local function stepAll(dt: number)
	local now = os.clock()
	local clockNow = Clock.now()
	for model, s in rigs do
		if model.Parent == nil then
			-- im Pool / noch nicht eingehängt: nicht rechnen
			s.orphan += dt
			if s.orphan > Config.orphanTimeout then
				table.insert(removeList, model)
			end
			continue
		end
		s.orphan = 0
		local holdUntil = holds[model]
		if holdUntil ~= nil then
			if clockNow < holdUntil then
				-- Hit-Stop: Pose steht kurz still
				continue
			end
			holds[model] = nil
		end
		if now >= s.nextLod then
			updateLod(s, now)
		end
		s.acc += dt
		if isHidden(model, s) then
			continue -- die Zeit läuft in s.acc weiter: kommt es ins Bild, wird sofort gerechnet
		end
		local interval = math.max(s.updateInterval, s.lodInterval, phoneInterval(model, s))
		if s.acc + 1e-4 >= interval then
			local stepDt = math.min(s.acc, Config.maxDelta * 3)
			s.acc = 0
			local ok, err = pcall(evaluate, s, stepDt)
			if not ok then
				warnOnce("eval:" .. s.dinoId, ("Fehler bei %s, Animation gestoppt: %s"):format(s.dinoId, tostring(err)))
				table.insert(removeList, model)
			elseif #s.tracks == 0 and not s.keep then
				-- nichts mehr zu tun: Pose ist zurückgesetzt, Eintrag entfernen
				table.insert(removeList, model)
			end
		elseif Config.reapplyOnSkippedFrames then
			Rig.reapply(s)
		end
	end
	if #removeList > 0 then
		for _, model in removeList do
			removeRig(model)
		end
		table.clear(removeList)
	end
end

local function onStep(rawDt: number)
	-- Uhr: Tempo (Labor-Zeitlupe), bei Pause steht alles (Bild für Bild über Clock.advance)
	local dt = Clock.scaleDt(math.min(rawDt, Config.maxDelta))
	if dt <= 0 then
		return
	end
	stepAll(dt)
end
Clock.onManual(function(dt: number)
	stepAll(math.min(dt, Config.maxDelta))
end)

local function ensureDriver()
	if connection then
		return
	end
	local event = Config.driverEvent
	if event == "Heartbeat" then
		connection = RunService.Heartbeat:Connect(onStep)
	elseif event == "RenderStepped" and RunService:IsClient() then
		connection = RunService.RenderStepped:Connect(onStep)
	else
		local ok, conn = pcall(function()
			return RunService.PreSimulation:Connect(onStep)
		end)
		if ok then
			connection = conn
		else
			connection = RunService.Stepped:Connect(function(_time: number, dt: number)
				onStep(dt)
			end)
		end
	end
end

-------------------------------------------------------------------------------- Rig anlegen
local function isModel(model: any): boolean
	return typeof(model) == "Instance" and model:IsA("Model")
end

local function getRig(model: Model, opts: PlayOptions?): State?
	local s = rigs[model]
	if s then
		return s
	end
	if noJoints[model] then
		return nil
	end
	local built = Rig.build(model, opts :: any)
	if not built then
		noJoints[model] = true
		local id = model:GetAttribute("DinoId")
		warnOnce(
			"nojoints:" .. tostring(id or model.Name),
			("Modell '%s' hat keine Gelenke (DinoBuilder.build mit animated = true bauen)"):format(tostring(id or model.Name))
		)
		return nil
	end
	local state = built :: State
	rigs[model] = state
	rigCount += 1
	table.insert(
		state.connections,
		model.Destroying:Connect(function()
			removeRig(model)
		end)
	)
	table.insert(
		state.connections,
		model:GetAttributeChangedSignal("Scale"):Connect(function()
			Rig.updateScale(state)
		end)
	)
	ensureDriver()
	return state
end

-------------------------------------------------------------------------------- Öffentliche Funktionen
--- Meldet ein Modell an, ohne etwas abzuspielen (optional; play() macht das selbst). Ein so angemeldetes
--- Modell bleibt angemeldet, bis stop(model)/detach(model) oder Destroy – auch wenn gerade nichts läuft.
--- opts.bodyPlan / opts.profile / opts.moveSpeed. Gibt false zurück, wenn das Modell keine Gelenke hat.
function Animations.attach(model: Model, opts: PlayOptions?): boolean
	if not isModel(model) then
		return false
	end
	local existing = rigs[model]
	if existing and opts and (opts.bodyPlan or opts.profile) then
		-- neu aufbauen (anderes Profil), laufende Spuren behalten
		local tracks = table.clone(existing.tracks)
		local moveSpeed = existing.moveSpeed
		removeRig(model)
		local s = getRig(model, opts)
		if s then
			s.tracks = tracks
			s.moveSpeed = moveSpeed
			s.keep = true
		end
		return s ~= nil
	end
	local s = getRig(model, opts)
	if s then
		s.keep = true
		if opts and opts.moveSpeed ~= nil then
			s.moveSpeed = opts.moveSpeed
		end
	end
	return s ~= nil
end

--- Spielt eine Animation. Gibt die Spur zurück (Felder duration, impactTime lesbar) oder nil.
function Animations.play(model: Model, name: string, opts: PlayOptions?): Track?
	if not isModel(model) then
		warnOnce("model", "play() braucht ein Model")
		return nil
	end
	local clip = CLIPS[name]
	if not clip then
		warnOnce("name:" .. tostring(name), "Unbekannte Animation '" .. tostring(name) .. "'")
		return nil
	end
	if RunService:IsServer() and not RunService:IsClient() then
		-- Transform wird nicht repliziert: auf dem Server bewegt sich für Spieler nichts.
		warnOnce("server", "Animations.play auf dem Server: Posen sind für Clients nicht sichtbar")
	end
	local s = getRig(model, opts)
	if not s then
		return nil
	end
	local o: PlayOptions = opts or {}
	if o.moveSpeed ~= nil then
		s.moveSpeed = o.moveSpeed
	end

	if clip.kind == "base" then
		local fade = o.fadeIn or Config.baseFade
		local found: Track? = nil
		for _, tr: Track in s.tracks do
			if tr.kind == "base" then
				if tr.name == name then
					found = tr
				else
					tr.target = 0
					tr.fadeOut = o.fadeOut or Config.baseFade
				end
			end
		end
		local speed = o.speed or 1
		local amp = o.intensity or 1
		if found then
			found.target = 1
			found.fadeIn = fade
			found.speed = speed
			found.amp = amp
			found.opts = o
			return found
		end
		local tr: Track = {
			name = name,
			kind = "base",
			fn = clip.fn,
			opts = o,
			realTime = 0,
			t = 0,
			length = math.huge,
			impact = nil,
			impactReal = nil,
			speed = speed,
			weight = 0,
			target = 1,
			fadeIn = fade,
			fadeOut = o.fadeOut or Config.baseFade,
			loop = true,
			hold = false,
			suppress = 0,
			amp = amp,
			style = nil,
			side = 0,
			markers = {},
			loopMarkers = nil,
			ended = false,
			duration = math.huge,
			impactTime = nil,
		}
		table.insert(s.tracks, 1, tr) -- Grund-Schleifen zuerst auswerten
		return tr
	end

	-- Einmal-Animation
	local timing = Actions.timing(name, s, o :: any)
	local speed = math.max(o.speed or 1, 0.05)
	local impactReal: number? = nil
	if o.impactTime and timing.impact and o.impactTime > 0.05 then
		impactReal = o.impactTime
	elseif o.duration and o.duration > 0.05 and not timing.loop then
		speed = timing.length / o.duration
	end
	local duration: number
	local impactTime: number?
	if impactReal and timing.impact then
		duration = impactReal + (timing.length - timing.impact) / speed
		impactTime = impactReal
	else
		duration = timing.length / speed
		impactTime = if timing.impact then timing.impact / speed else nil
	end

	-- gleiche Animation läuft schon: alte Instanz schnell ausblenden
	for _, tr: Track in s.tracks do
		if tr.name == name and tr.target > 0 then
			tr.target = 0
			tr.fadeOut = Config.restartFade
		end
	end
	if name == "KO" then
		-- K.O. beendet alle anderen Einmal-Animationen
		for _, tr: Track in s.tracks do
			if tr.kind == "action" and tr.name ~= "KO" then
				tr.target = 0
				tr.fadeOut = Config.restartFade
			end
		end
	end

	local markers: { { t: number, name: string, fired: boolean } } = {}
	for _, m in timing.markers do
		table.insert(markers, { t = m.t, name = m.name, fired = false })
	end
	local side = o.side or 0
	if name == "KO" and side == 0 then
		side = if math.random() < 0.5 then -1 else 1
	end
	local hold = if o.hold ~= nil then o.hold else timing.hold
	local loop = if o.loop ~= nil then o.loop else timing.loop
	local tr: Track = {
		name = name,
		kind = "action",
		fn = clip.fn,
		opts = o,
		realTime = 0,
		t = 0,
		length = timing.length,
		impact = timing.impact,
		impactReal = impactReal,
		speed = speed,
		weight = if (o.fadeIn or Config.actionFadeIn) <= 0 then 1 else 0,
		target = 1,
		fadeIn = o.fadeIn or Config.actionFadeIn,
		fadeOut = o.fadeOut or Config.actionFadeOut,
		loop = loop,
		hold = hold,
		suppress = timing.suppress,
		amp = timing.amp * (o.intensity or 1),
		style = timing.style,
		side = side,
		markers = markers,
		loopMarkers = timing.loopMarkers,
		ended = false,
		duration = duration,
		impactTime = impactTime,
	}
	table.insert(s.tracks, tr)
	return tr
end

--- Stoppt eine Animation (blendet aus, fade in Sekunden, 0 = sofort) oder ohne Namen alles:
--- ohne fade sofort Ruhepose und Abmelden, mit fade erst ausblenden.
function Animations.stop(model: Model, name: string?, fade: number?)
	local s = rigs[model]
	if not s then
		return
	end
	if name == nil then
		if fade and fade > 0 then
			for _, tr: Track in s.tracks do
				tr.target = 0
				tr.fadeOut = fade
			end
		else
			removeRig(model)
		end
		return
	end
	for _, tr: Track in s.tracks do
		if tr.name == name then
			tr.target = 0
			if fade ~= nil then
				tr.fadeOut = fade
				if fade <= 0 then
					tr.weight = 0
				end
			else
				tr.fadeOut = if tr.kind == "base" then Config.baseFade else Config.actionFadeOut
			end
		end
	end
end

--- Meldet ein Modell sofort ab und setzt die Pose zurück (wie stop(model)).
function Animations.detach(model: Model)
	removeRig(model)
end

--- Laufgeschwindigkeit in Studs/s für Walk (nil = Standard aus Grösse). Legt kein Modell neu an.
function Animations.setMoveSpeed(model: Model, studsPerSecond: number?)
	local s = rigs[model]
	if s then
		s.moveSpeed = studsPerSecond
	end
end

--- Kurve in Radiant (+ = links, 0 = geradeaus): der ganze Körper biegt sich mit. Legt kein Modell neu an.
--- Freier Flug (Drachen-Park, 21.12.2026): "Walk" schlägt dann kräftig mit den Flügeln und legt die Beine nach hinten an.
function Animations.setFlying(model: Model, on: boolean)
	local s = rigs[model]
	if s then
		(s :: any).flying = on or nil
	end
end

function Animations.setSteer(model: Model, angle: number)
	local s = rigs[model]
	if s then
		s.steer = angle
	end
end

--- Fressen: wie weit vor der Körpermitte das Maul am Boden ankommt (Studs), dazu die erreichte Maul-Höhe.
function Animations.eatReach(model: Model, foodHeight: number): (number?, number?)
	local s = getRig(model, nil)
	if s == nil then
		return nil, nil
	end
	local pose = Locomotion.eatPose(s, foodHeight)
	return pose.reach, pose.tip
end

--- Mindest-Abstand zwischen zwei Neuberechnungen dieses Modells (0 = jede Frame). Zusätzlich zum Abstands-LOD.
function Animations.setUpdateInterval(model: Model, seconds: number)
	local s = rigs[model]
	if s then
		s.updateInterval = math.max(seconds, 0)
	end
end

--- true, wenn (die genannte oder irgendeine) Animation auf dem Modell läuft und nicht ausgeblendet wird.
function Animations.isPlaying(model: Model, name: string?): boolean
	local s = rigs[model]
	if not s then
		return false
	end
	for _, tr: Track in s.tracks do
		if tr.target > 0 and (name == nil or tr.name == name) then
			return true
		end
	end
	return false
end

--- Echte Länge einer Einmal-Animation in Sekunden (Victory: Intro + eine Runde) und Treffer-Zeitpunkt.
--- model ist optional (für den Doppelschlag-Marker einiger Spezial-Bewegungen).
function Animations.getLength(name: string, opts: PlayOptions?, model: Model?): (number?, number?)
	local clip = CLIPS[name]
	if not clip or clip.kind == "base" then
		return nil, nil
	end
	local s = if model then rigs[model] else nil
	local timing = Actions.timing(name, s, opts :: any)
	local o: PlayOptions = opts or {}
	local speed = math.max(o.speed or 1, 0.05)
	if o.impactTime and timing.impact then
		return o.impactTime + (timing.length - timing.impact) / speed, o.impactTime
	end
	if o.duration and o.duration > 0.05 and not timing.loop then
		speed = timing.length / o.duration
	end
	return timing.length / speed, if timing.impact then timing.impact / speed else nil
end

--- Gangart und Bauplan, die für ein Modell benutzt werden (Debug/Studio-Test).
function Animations.describe(model: Model): { [string]: any }?
	local s = rigs[model] or getRig(model, nil)
	if not s then
		return nil
	end
	local names = {}
	for _, tr: Track in s.tracks do
		table.insert(names, tr.name)
	end
	return {
		dinoId = s.dinoId,
		plan = s.plan,
		gait = s.gait,
		scale = s.scale,
		tempo = s.tempo,
		joints = #s.list,
		neck = #s.neck,
		tail = #s.tail,
		splayHind = s.splayHind,
		splayFront = s.splayFront,
		wingsDown = s.wingsDown,
		attack = s.P.attack,
		special = s.P.special,
		tracks = names,
	}
end

--[[
	Prüfung ohne Warten (Angriffs-Labor in Studio, Angriffsanimationen 11.12.2026): spielt `name` auf `model` und
	rechnet die Spur sofort in festen Schritten (dt, Standard 1/30 s) bis zum Ende durch. Rückgabe
	{ ok, err?, length, impact, markers = { { name, t } } } (t = echte Sekunden ab Start). Danach Ruhepose.
]]
function Animations.simulate(model: Model, name: string, opts: PlayOptions?, dt: number?): { [string]: any }
	local tr = Animations.play(model, name, opts)
	local s = rigs[model]
	if tr == nil or s == nil then
		return { ok = false, err = "keine Spur (Modell ohne Gelenke?)", markers = {} }
	end
	local step = math.clamp(dt or 1 / 30, 1 / 240, 0.1)
	local out: { [string]: any } = { ok = true, length = tr.duration, impact = tr.impactTime, markers = {} }
	local seen: { [any]: boolean } = {}
	local t = 0
	while t < 30 and not tr.ended do
		local ok, err = pcall(evaluate, s, step)
		t += step
		if not ok then
			out.ok = false
			out.err = tostring(err)
			break
		end
		for _, m in tr.markers do
			if m.fired and not seen[m] then
				seen[m] = true
				table.insert(out.markers, { name = m.name, t = t })
			end
		end
	end
	Animations.stop(model, nil)
	return out
end

--[[
	Angriffs-Labor 14.12.2026: Hit-Stop. Das Modell bleibt `seconds` Uhr-Sekunden in seiner Pose stehen (Marker und
	Spuren laufen danach weiter, nichts geht verloren).
]]
function Animations.hold(model: Model, seconds: number)
	if typeof(model) == "Instance" and seconds > 0 then
		holds[model] = math.max(holds[model] or 0, Clock.now() + seconds)
	end
end

--- Gemeinsame Uhr (Clock.luau): Effekte, Timing und Labor rechnen damit.
Animations.Clock = Clock

--- Anzahl gerade angemeldeter Modelle (Debug).
function Animations.getActiveCount(): number
	return rigCount
end

return Animations
