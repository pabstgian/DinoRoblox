--!strict
--[[
	BattleUIController/Strikes.luau – Timing der Angriffe (Angriffsanimationen 11.12.2026).

	Der Server meldet einen Treffer in dem Moment, in dem er rechnet (Hit-Ereignis). Damit Schaden, Zahl und die
	Hit-Reaktion des Ziels genau auf den Einschlag der Animation fallen (Marker "Impact", "Impact2" …), startet
	Strikes den Angriff beim Ereignis und hält die Anzeige (die Funktion `show` aus dem Hit-Handler in init.luau)
	bis zum passenden Marker zurück. Nie früher, höchstens bis zur Sicherheitsfrist (DEADLINE), dann alles sofort.

	Normalangriff: Hit (Normal) -> Animation "Attack" mit dem Rezept des Dinos; mehrere Hit-Ereignisse desselben
	  Angriffs (Mehrfachtreffer, gleiches Paket) verteilen sich auf die Marker: Treffer j am Marker min(j, n).
	  Marker ohne eigenen Treffer: kurzes Zucken des Ziels. Effekte: AttackFx:normalHit.
	  Während der Dino zur Bubble-Attacke ausholt, greift der Server weiter normal an: diese Treffer erscheinen
	  sofort und ohne eigene Angriffs-Animation (das Ausholen läuft weiter).
	Bubble-Attacke / Super: ComboStart -> Ausholen bis zum Einschlag (Super: impactAt kommt mit; Spezial: aus
	  Pattern (eigener Dino) oder BlockWarning (Gegner), sonst vorläufig lang und beim Special-Ereignis schnell
	  ausgelöst). Der Einschlag wird um die halbe Netz-Verzögerung nach hinten gelegt, damit die Server-Treffer
	  (die erst nach dem Einschlag auf dem Server losgeschickt werden) meist schon da sind. Am Marker spielen die
	  Einschlag-Effekte immer (sind die Treffer noch unterwegs: an allen Gegnern auf dem Feld), Zahl und
	  Hit-Reaktion kommen mit dem Treffer, frühestens am Marker. Special-Ereignis -> Einschlag-Splitter/Zoom
	  (Funktion aus dem Special-Handler) am Marker.
	Ausgewichen: Ziel macht einen Seitschritt ("Dodge"). K.O.: Strikes.afterIncoming zeigt ihn erst, wenn alle
	  Treffer auf den Dino zu sehen waren. Abbruch: Strikes.cancel (ComboCancel, Verlassen, K.O. des Angreifers):
	  offene Treffer sofort, Effekte weg, Ausholen stoppt.

	Alle Funktionen nehmen `v` = Kampf-Ansicht oder Zuschauer-Eintrag aus init.luau (Felder arena, state).
]]

local Players = game:GetService("Players")

-- Angriffs-Uhr (14.12.2026): Fristen und Einschlag-Zeiten laufen mit der Uhr der Animationen, damit Zeitlupe und
-- Pause im Angriffs-Labor keine Treffer vorzeitig auslösen. Im Spiel läuft sie mit Tempo 1.
local Clock = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Animations"):WaitForChild("Clock") :: ModuleScript
) :: any

local GodlyScene = require(script.Parent:WaitForChild("GodlyScene") :: ModuleScript)
local Strikes = {}

local DEADLINE = 1.3 -- Sekunden nach dem geplanten Einschlag: spätestens dann wird alles gezeigt
local SAME_BATCH = 0.06 -- Hit-Ereignisse desselben Angriffs kommen im selben Paket
local PROVISIONAL = 4.0 -- Spezial ohne bekannten Einschlag: so lange ausholen, bis das Special-Ereignis kommt
local RELEASE = 0.2 -- schneller Schlag, wenn der Einschlag schon da ist
local MAX_LAG = 0.3 -- höchstens so viel Netz-Verzögerung ausgleichen

local HK_NORMAL, HK_SPECIAL, HK_SUPER = 1, 2, 3
local FLAG_DODGED = 4

local Rules: any = nil
local function now(): number
	if Rules == nil then
		local ok, result = pcall(function()
			local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5)
			local battle = shared and shared:WaitForChild("Battle", 5)
			local m = battle and battle:FindFirstChild("Rules")
			return if m then require(m :: ModuleScript) else nil
		end)
		Rules = if ok and type(result) == "table" then result else false
	end
	if Rules and type(Rules.now) == "function" then
		return Rules.now()
	end
	return workspace:GetServerTimeNow()
end

--- Halbe Netz-Verzögerung (Server -> Client) in Sekunden.
local function lag(): number
	local player = Players.LocalPlayer
	if player == nil then
		return 0
	end
	local ok, ping = pcall(player.GetNetworkPing, player)
	if not ok or type(ping) ~= "number" then
		return 0.05
	end
	return math.clamp(ping * 0.5, 0, MAX_LAG)
end
Strikes.lag = lag

local function stateOf(v: any): any
	local st = v.strikeState
	if st == nil then
		st = { normal = {}, bubble = {}, incoming = {}, waiting = {} }
		v.strikeState = st
	end
	return st
end

local function safe(fn: any)
	if type(fn) == "function" then
		local ok, err = pcall(fn)
		if not ok then
			warn(`[Strikes] {tostring(err)}`)
		end
	end
end

--- Zahl der Treffer-Marker einer Spur ("Impact", "Impact2", …).
local function markerCount(track: any): number
	local n = 0
	if type(track) == "table" and type(track.markers) == "table" then
		for _, m in track.markers do
			if type(m.name) == "string" and string.sub(m.name, 1, 6) == "Impact" then
				n += 1
			end
		end
	end
	return math.max(n, 1)
end

local function markerIndex(name: string): number?
	if name == "Impact" then
		return 1
	end
	local k = tonumber(string.match(name, "^Impact(%d+)$"))
	return k
end

-------------------------------------------------------------------------------- Eingehende Treffer, K.O.
local function addIncoming(v: any, ref: number)
	local st = stateOf(v)
	st.incoming[ref] = (st.incoming[ref] or 0) + 1
end

local function doneIncoming(v: any, ref: number)
	local st = stateOf(v)
	local n = (st.incoming[ref] or 1) - 1
	if n <= 0 then
		st.incoming[ref] = nil
		local list = st.waiting[ref]
		if list then
			st.waiting[ref] = nil
			for _, fn in list do
				safe(fn)
			end
		end
	else
		st.incoming[ref] = n
	end
end

--- fn sofort, oder wenn alle angekündigten Treffer auf `ref` gezeigt sind (K.O. nach dem letzten Treffer).
function Strikes.afterIncoming(v: any, ref: number, fn: () -> ())
	local st = stateOf(v)
	if (st.incoming[ref] or 0) <= 0 then
		safe(fn)
		return
	end
	local list = st.waiting[ref]
	if list == nil then
		list = {}
		st.waiting[ref] = list
	end
	table.insert(list, fn)
end

-------------------------------------------------------------------------------- Ziele
local function targetsOf(v: any, ref: number): () -> { any }
	return function(): { any }
		local out = {}
		local state = v.state
		local arena = v.arena
		local me = state and state.units and state.units[ref]
		if state == nil or arena == nil or me == nil then
			return out
		end
		for _, unit in state.order do
			if unit.side ~= me.side and unit.onField and not unit.defeated then
				local actor = arena.actors[unit.ref]
				if actor ~= nil then
					table.insert(out, actor)
				end
			end
		end
		return out
	end
end

-------------------------------------------------------------------------------- Auslösen am Marker
local function fxHit(v: any, s: any, target: number, index: number, flags: number?, last: boolean)
	local fx = v.arena and v.arena.fx
	if fx == nil then
		return
	end
	if s.kind == "normal" then
		pcall(fx.normalHit, fx, s.ref, target, index, flags, last)
	else
		pcall(fx.bubbleHit, fx, s.ref, target, index, flags, s.isSuper)
	end
end

--[[
	Marker `index` erreicht (oder Nachzügler / Frist): Treffer j mit min(j, n) <= index zeigen. quiet = nur offene
	Anzeigen nachholen (Abbruch), keine Effekte.
]]
local function release(v: any, s: any, index: number, quiet: boolean?)
	if s.done then
		return
	end
	local n = s.markers
	local last = index >= n
	local fresh = index > s.fired
	local shown = false
	for j, item in s.queue do
		local at = math.min(j, n)
		if not item.shown and (at <= index or last) then
			item.shown = true
			shown = true
			safe(item.show)
			if not quiet then
				if item.flags ~= nil and bit32.band(item.flags, FLAG_DODGED) ~= 0 then
					pcall(v.arena.play, v.arena, item.target, "Dodge")
				end
				-- Effekt am Marker, ausser er lief dort schon ohne Treffer (Treffer kam zu spät)
				if not s.fxDone[at] or s.kind == "normal" then
					s.fxDone[at] = true
					fxHit(v, s, item.target, at, item.flags, at >= n)
				end
			end
			doneIncoming(v, item.target)
		end
	end
	if fresh and not shown and not quiet then
		s.fxDone[index] = true
		local first = s.queue[1]
		if first ~= nil then
			-- Marker ohne eigenen Treffer: das Ziel zuckt, kleiner Effekt
			pcall(v.arena.play, v.arena, first.target, "Hit")
			fxHit(v, s, first.target, index, first.flags, last)
		elseif s.kind == "bubble" then
			-- Treffer noch unterwegs: Einschlag an den Gegnern auf dem Feld (Zahl folgt mit dem Treffer)
			for i, actor in targetsOf(v, s.ref)() do
				if i <= 3 then
					fxHit(v, s, actor.ref, index, nil, last)
				end
			end
		end
	end
	if s.onImpact and fresh then
		local fns = s.onImpact
		s.onImpact = nil
		for _, fn in fns do
			safe(fn)
		end
	end
	s.fired = math.max(s.fired, index)
	if last then
		s.impacted = true
	end
end

local function finish(v: any, s: any, quiet: boolean?)
	if s.done then
		return
	end
	if quiet then
		s.onImpact = nil
	end
	release(v, s, math.max(s.markers, 1), quiet)
	s.done = true
	local st = stateOf(v)
	local slot = st[s.kind]
	if slot[s.ref] == s then
		slot[s.ref] = nil
	end
end

local function armDeadline(v: any, s: any, seconds: number)
	s.deadlineToken = (s.deadlineToken or 0) + 1
	local token = s.deadlineToken
	Clock.delay(seconds, function()
		if not s.done and s.deadlineToken == token then
			finish(v, s)
		end
	end)
end

local function onMarker(v: any, s: any, name: string)
	if s.done then
		return
	end
	local index = markerIndex(name)
	if index == nil then
		return
	end
	release(v, s, index)
	if index >= s.markers and s.kind == "normal" then
		s.done = true
		local st = stateOf(v)
		if st.normal[s.ref] == s then
			st.normal[s.ref] = nil
		end
	end
	-- Bubble: bleibt bis zur Frist offen, damit späte Server-Treffer noch dazugehören
end

local function newStrike(kind: string, ref: number, isSuper: boolean?): any
	return {
		kind = kind,
		ref = ref,
		isSuper = isSuper == true,
		started = os.clock(),
		queue = {},
		markers = 1,
		fired = 0,
		fxDone = {},
		done = false,
	}
end

-------------------------------------------------------------------------------- Normalangriff
local function startNormal(v: any, ref: number): any?
	local s: any = newStrike("normal", ref)
	local track = nil
	local ok, result = pcall(v.arena.playAttack, v.arena, ref, "Attack", {
		onMarker = function(name: string)
			onMarker(v, s, name)
		end,
	})
	if ok then
		track = result
	end
	if track == nil then
		return nil
	end
	s.markers = markerCount(track)
	local impact = tonumber(track.impactTime) or 0.3
	armDeadline(v, s, impact + 0.25 * s.markers + DEADLINE)
	stateOf(v).normal[ref] = s
	return s
end

--- Holt der Dino gerade zur Bubble-Attacke aus (noch vor dem Einschlag)?
local function windingUp(v: any, ref: number): boolean
	local b = stateOf(v).bubble[ref]
	return b ~= nil and not b.done and not b.impacted and b.fired == 0
end

--[[
	Hit-Ereignis. show = Anzeige des Treffers (Zahl, Hit-Reaktion, Sound, HUD), wird am Marker aufgerufen.
	Gibt immer sofort zurück; ohne Animation (kein Modell/Modul) wird show sofort gezeigt.
]]
function Strikes.onHit(v: any, attackerRef: any, targetRef: number, kind: number?, flags: number?, show: () -> ())
	if type(attackerRef) ~= "number" or attackerRef == 0 or v.arena == nil then
		safe(show)
		return
	end
	local st = stateOf(v)
	local s
	if kind == HK_NORMAL then
		if windingUp(v, attackerRef) then
			-- Server greift während des Ausholens weiter an: Treffer gleich zeigen, Ausholen nicht stören
			safe(show)
			return
		end
		s = st.normal[attackerRef]
		if s == nil or s.done or s.fired > 0 or os.clock() - s.started > SAME_BATCH then
			if s ~= nil and not s.done then
				finish(v, s)
			end
			s = startNormal(v, attackerRef)
		end
	elseif kind == HK_SPECIAL or kind == HK_SUPER then
		s = st.bubble[attackerRef]
		if s == nil or s.done then
			-- Spezial ohne gesehenes Ausholen: schneller Schlag jetzt
			s = Strikes.onSpecial(v, attackerRef, kind == HK_SUPER, nil)
		end
	else
		-- Blutung, Rückschlag usw.: sofort
		safe(show)
		return
	end
	if s == nil then
		safe(show)
		return
	end
	table.insert(s.queue, { target = targetRef, flags = flags, show = show, shown = false })
	addIncoming(v, targetRef)
	local at = math.min(#s.queue, s.markers)
	if s.fired >= at then
		-- Marker schon vorbei (späte Meldung): sofort
		release(v, s, s.fired)
	end
end

-------------------------------------------------------------------------------- Bubble-Attacke
--- Startet (oder startet neu) das Ausholen der Bubble-Attacke mit Einschlag in `impactIn` Sekunden.
local function playBubble(v: any, s: any, impactIn: number)
	impactIn = math.max(impactIn, 0.12)
	s.impactClock = Clock.now() + impactIn
	s.fired = 0
	s.impacted = false
	table.clear(s.fxDone)
	local clip = if s.isSuper then "Super" else "Special"
	local track = nil
	local ok, result = pcall(v.arena.playAttack, v.arena, s.ref, clip, {
		impactTime = impactIn,
		onMarker = function(name: string)
			if s.track == track then
				onMarker(v, s, name)
			end
		end,
	})
	if ok then
		track = result
	end
	s.track = track
	if track == nil then
		-- kein Modell oder kein Animations-Modul: Einschlag per Zeit
		s.markers = 1
		Clock.delay(impactIn, function()
			if not s.done and s.track == nil then
				onMarker(v, s, "Impact")
			end
		end)
	else
		s.markers = markerCount(track)
	end
	local fx = v.arena.fx
	if fx then
		pcall(fx.bubbleStart, fx, s.ref, targetsOf(v, s.ref), impactIn, s.isSuper)
	end
	armDeadline(v, s, impactIn + 0.3 * s.markers + DEADLINE)
end

--[[
	ComboStart: der Dino setzt zur Bubble-Attacke (isSuper: Super) an. impactAt = Server-Zeit des Einschlags oder 0
	(unbekannt). Wiederholte Meldung (Einschlag verschoben) passt das Timing an.
]]
function Strikes.onComboStart(v: any, ref: number, isSuper: boolean, impactAt: any)
	if v.arena == nil then
		return
	end
	local st = stateOf(v)
	local s = st.bubble[ref]
	local known = type(impactAt) == "number" and impactAt > 0
	if s ~= nil and not s.done and not s.impacted and s.fired == 0 and s.isSuper == isSuper then
		if known then
			Strikes.setImpact(v, ref, impactAt)
		end
		return
	end
	if s ~= nil and not s.done then
		finish(v, s)
	end
	local normal = st.normal[ref]
	if normal ~= nil and not normal.done then
		finish(v, normal)
	end
	s = newStrike("bubble", ref, isSuper)
	s.provisional = not known
	st.bubble[ref] = s
	if known then
		local remaining = impactAt - now() + lag()
		if isSuper and v.state.mode ~= "BossRaid" and GodlyScene.start(v, ref, remaining) then
			s.impactClock = Clock.now() + remaining
			local arena = v.arena
			-- The lab can be paused or slowed. A live battle follows server time,
			-- even if frames are dropped while the cinematic loads.
			local function release()
				if v.arena == arena and not s.done and not s.track and s.fired == 0 then
					GodlyScene.stop(v, ref)
					local left = if v.ids then s.impactClock - Clock.now() else impactAt - now() + lag()
					playBubble(v, s, math.max(left, 0.12))
				end
			end
			if v.ids then
				Clock.delay(remaining - GodlyScene.release, release)
			else
				task.delay(math.max(0, impactAt - now() + lag() - GodlyScene.release), release)
			end
		else
			playBubble(v, s, remaining)
		end
	else
		-- Pattern/BlockWarning im selben Paket liefern den Einschlag gleich nach; sonst vorläufig lang ausholen
		task.defer(function()
			if not s.done and s.provisional and s.track == nil and s.impactClock == nil then
				playBubble(v, s, PROVISIONAL)
			end
		end)
	end
end

--- Einschlag-Zeit (Server-Zeit) für den laufenden Spezial eines Dinos (Pattern, BlockWarning, verschobener Einschlag).
function Strikes.setImpact(v: any, ref: any, impactAt: any)
	if type(ref) ~= "number" or type(impactAt) ~= "number" or impactAt <= 0 or v.arena == nil then
		return
	end
	local s = stateOf(v).bubble[ref]
	if s == nil or s.done or s.impacted or s.fired > 0 then
		return
	end
	local impactIn = impactAt - now() + lag()
	if s.impactClock ~= nil and not s.provisional and math.abs((s.impactClock - Clock.now()) - impactIn) < 0.08 then
		return
	end
	s.provisional = false
	playBubble(v, s, impactIn)
end

--[[
	Special-Ereignis (Einschlag auf dem Server). visual = Einschlag-Splitter/Wackeln/Zoom aus dem Special-Handler,
	läuft am Marker "Impact". Liegt der geplante Einschlag noch weit vorn (vorläufig), wird schnell ausgelöst.
	Rückgabe: der Bubble-Eintrag (für die folgenden Hit-Ereignisse) oder nil.
]]
function Strikes.onSpecial(v: any, ref: number, isSuper: boolean, visual: (() -> ())?): any?
	if v.arena == nil then
		safe(visual)
		return nil
	end
	local st = stateOf(v)
	local s = st.bubble[ref]
	if s == nil or s.done then
		s = newStrike("bubble", ref, isSuper)
		st.bubble[ref] = s
		playBubble(v, s, RELEASE)
	elseif s.fired == 0 and (s.impactClock == nil or s.impactClock - Clock.now() > 0.35) then
		s.provisional = false
		playBubble(v, s, RELEASE)
	end
	if visual then
		if s.fired >= 1 then
			safe(visual)
		else
			s.onImpact = s.onImpact or {}
			table.insert(s.onImpact, visual)
		end
	end
	return s
end

--- Bricht die Angriffe eines Dinos ab (ComboCancel, Verlassen, K.O.): offene Treffer sofort, Effekte weg.
function Strikes.cancel(v: any, ref: number)
	GodlyScene.stop(v, ref)
	local st = stateOf(v)
	local b = st.bubble[ref]
	if b ~= nil then
		local stop = not b.done and b.fired == 0
		finish(v, b, true)
		if stop and v.arena and type(v.arena.stopAttack) == "function" then
			pcall(v.arena.stopAttack, v.arena, ref)
		end
	end
	local n = st.normal[ref]
	if n ~= nil then
		finish(v, n, true)
	end
	local fx = v.arena and v.arena.fx
	if fx then
		pcall(fx.cancel, fx, ref)
	end
end

--- Ansicht schliesst: alles vergessen (nichts wird mehr angezeigt, laufende Fristen gehen ins Leere).
function Strikes.flushAll(v: any)
	GodlyScene.stop(v)
	local st = stateOf(v)
	for _, kind in { "normal", "bubble" } do
		for ref, s in st[kind] do
			s.done = true
			st[kind][ref] = nil
		end
	end
	table.clear(st.waiting)
	table.clear(st.incoming)
end

return Strikes
