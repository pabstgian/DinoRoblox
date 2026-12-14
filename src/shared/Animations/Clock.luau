--!strict
--[[
	Animations/Clock.luau – gemeinsame Uhr der Angriffe (Angriffs-Labor 14.12.2026).

	Animation (Shared.Animations), Effekte (AttackFx, AttackFxBlocks), Timing (Strikes) und die Arena-Bewegung
	rechnen mit dieser Uhr statt mit os.clock/task.delay/TweenService. Im Spiel läuft sie immer mit Tempo 1 und
	verhält sich wie die echte Zeit (je Bild höchstens MAX_DT, wie die Animationen). Nur das Angriffs-Labor
	(Studio) stellt Zeitlupe, Pause und Bild-für-Bild ein.

	    Clock.now()                Uhrzeit in Sekunden (nur vorwärts, steht bei Pause)
	    Clock.delay(sec, fn)       fn nach sec Uhr-Sekunden (Rückgabe: Griff mit :cancel())
	    Clock.listen(fn)           fn(dt) je Uhr-Schritt (dt > 0), Rückgabe: Trennen-Funktion
	    Clock.setScale(k)          Tempo 0.05 .. 1 (Labor)
	    Clock.setPaused(on)        Pause (Labor)
	    Clock.advance(dt)          bei Pause oder Handbetrieb: einen Schritt von dt Sekunden weiter (Bild für Bild)
	    Clock.setManual(on)        Handbetrieb: die Uhr läuft nur noch über Clock.advance (Vorschau im Edit-Modus)
	    Clock.scaleDt(rawDt)       für Treiber mit eigenem Takt: rawDt × Tempo, 0 bei Pause/Handbetrieb
	    Clock.onManual(fn)         fn(dt) bei Clock.advance (Treiber mit eigenem Takt, z. B. Animationen)
	    Clock.onChange(fn)         fn(scale, paused) bei Tempo-/Pause-Wechsel (Partikel: TimeScale)
	    Clock.reset()              Tempo 1, keine Pause (Labor schliesst)
]]

local RunService = game:GetService("RunService")

local Clock = {}

local MAX_DT = 0.1

local now = 0
local scale = 1
local paused = false
local manual = false

type Timer = { at: number, fn: () -> (), cancelled: boolean, cancel: (Timer) -> () }
local timers: { Timer } = {}
local listeners: { [number]: (number) -> () } = {}
local listenerOrder: { number } = {}
local nextListener = 0
local manualHooks: { (number) -> () } = {}
local changeHooks: { (number, boolean) -> () } = {}
local connection: RBXScriptConnection? = nil

local function cancelTimer(self: Timer)
	self.cancelled = true
end

local function safe(fn: any, ...: any)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn(`[Clock] {tostring(err)}`)
	end
end

--- Einen Uhr-Schritt rechnen: Zuhörer, dann fällige Zeitgeber.
local function step(dt: number)
	if dt <= 0 then
		return
	end
	now += dt
	-- Zuhörer in Anmelde-Reihenfolge (neue erst ab dem nächsten Schritt)
	local order = table.clone(listenerOrder)
	for _, id in order do
		local fn = listeners[id]
		if fn then
			safe(fn, dt)
		end
	end
	if #timers > 0 then
		local due = {}
		local keep = {}
		for _, t in timers do
			if t.cancelled then
				continue
			elseif t.at <= now + 1e-6 then
				table.insert(due, t)
			else
				table.insert(keep, t)
			end
		end
		timers = keep
		table.sort(due, function(a, b)
			return a.at < b.at
		end)
		for _, t in due do
			if not t.cancelled then
				safe(t.fn)
			end
		end
	end
end

local function tick(rawDt: number)
	if paused or manual then
		return
	end
	step(math.min(rawDt, MAX_DT) * scale)
end

local function ensureDriver()
	if connection ~= nil then
		return
	end
	local ok, conn = pcall(function()
		if RunService:IsClient() then
			return RunService.RenderStepped:Connect(tick)
		end
		return RunService.Heartbeat:Connect(tick)
	end)
	if ok then
		connection = conn
	else
		connection = RunService.Heartbeat:Connect(tick)
	end
end

function Clock.now(): number
	ensureDriver()
	return now
end

function Clock.delay(seconds: number, fn: () -> ()): Timer
	ensureDriver()
	local t: Timer = { at = now + math.max(seconds, 0), fn = fn, cancelled = false, cancel = cancelTimer }
	table.insert(timers, t)
	return t
end

function Clock.listen(fn: (number) -> ()): () -> ()
	ensureDriver()
	nextListener += 1
	local id = nextListener
	listeners[id] = fn
	table.insert(listenerOrder, id)
	return function()
		if listeners[id] then
			listeners[id] = nil
			local i = table.find(listenerOrder, id)
			if i then
				table.remove(listenerOrder, i)
			end
		end
	end
end

function Clock.scaleDt(rawDt: number): number
	if paused or manual then
		return 0
	end
	return rawDt * scale
end

function Clock.onManual(fn: (number) -> ())
	table.insert(manualHooks, fn)
end

function Clock.onChange(fn: (number, boolean) -> ())
	table.insert(changeHooks, fn)
end

local function changed()
	for _, fn in changeHooks do
		safe(fn, scale, paused)
	end
end

function Clock.setScale(k: number)
	local v = math.clamp(k, 0.05, 1)
	if v ~= scale then
		scale = v
		changed()
	end
end

function Clock.setPaused(on: boolean)
	if on ~= paused then
		paused = on
		changed()
	end
end

function Clock.scale(): number
	return scale
end

function Clock.paused(): boolean
	return paused
end

function Clock.setManual(on: boolean)
	manual = on
end

--- Bei Pause oder Handbetrieb: dt Sekunden weiter (Bild für Bild). Sonst wirkungslos (die Uhr läuft ja).
function Clock.advance(dt: number)
	if not (paused or manual) or dt <= 0 then
		return
	end
	for _, fn in manualHooks do
		safe(fn, dt)
	end
	step(dt)
end

function Clock.reset()
	local was = scale ~= 1 or paused
	scale = 1
	paused = false
	manual = false
	if was then
		changed()
	end
end

return Clock
