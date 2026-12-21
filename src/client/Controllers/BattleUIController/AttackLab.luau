--!strict
--[[
	BattleUIController/AttackLab.luau – Angriffs-Labor, NUR in Roblox Studio (Angriffsanimationen 11.12.2026).

	Knopf "Angriffe" unten links (nur Studio; während eines Kampfes gesperrt). Das Labor baut eine Test-Arena mit
	der echten Arena-Klasse: links der gewählte Dino (und auf Wunsch ein Vergleichs-Dino daneben), rechts ein Ziel.
	Normalangriff / Bubble / Super laufen über denselben Weg wie im Kampf (Strikes -> Arena:playAttack -> AttackFx),
	mit nachgestellten Server-Ereignissen (Hit, ComboStart + Pattern, Special).

	Liste: alle Arten und Hybride mit Seltenheit, Stufe (S1–S5, H = Hybrid) und Status. Status:
	  ok          Modell gebaut, alle drei Angriffe ohne Fehler, Marker-Zahl = Treffer, Einschlag pünktlich
	  !  …        Befund (z. B. "kein Modell", "Marker 2/3", "Einschlag 0.21 s zu früh", Fehlertext)
	Optionen: Treffer-Art (normal, Krit, Blockiert, Ausgewichen), Arena-Typ, Effekt-Qualität, als Boss.
	"Alle prüfen": Schnellprüfung aller Einträge ohne Warten (Animations.simulate) + jeder Effekt-Baustein einmal.

	Politur 14.12.2026 – Werkzeuge zum genauen Hinsehen (alles über die Angriffs-Uhr Shared.Animations.Clock):
	  Tempo       1× / 0,5× / 0,25× / 0,1× (Taste T). Animation, Effekte, Timing und Arena-Bewegung laufen gemeinsam.
	  Pause       Leertaste. "Bild ▶" (Taste .) geht ein Bild (1/60 s) weiter. "◀ Bild" (Taste ,) spielt die
	              Aktion neu ab und hält ein Bild früher an (Partikel lassen sich nicht rückwärts rechnen; dauert
	              so lange wie die Stelle im Angriff).
	  Schleife    wiederholt die letzte Aktion endlos (Taste L).
	  Kamera      Kampf / Beide / Angreifer / Ziel / Oben (Taste K).
	  Liste       Dinos oder Bausteine (Galerie): jeder Effekt-Baustein einzeln, in den Farben des gewählten Dinos,
	              mit Gruppe und Vorlage (GIF aus dem VFX-Ordner).
	  Messwerte   Zeit seit Start (Sekunden und Bild), Tempo, Effekt-Objekte jetzt / Spitze (Teile, Partikel-Geber,
	              Linien), gespielte Bausteine, Hit-Stops, Bilder pro Sekunde.
	  Tasten 1 / 2 / 3: Normal, Bubble, Super. Hit-Stop lässt sich zum Vergleich abschalten.

	Aus der Studio-Befehlszeile (Client): require(...AttackLab).checkAll() / .checkBlocks() liefern einen Bericht;
	.setTempo(k) .pause(on) .stepFrame() .seek(t) .setLoop(on) .camera(name) .playBlock("beam:void") .metrics().
]]

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local AttackLab = {}

local HK_NORMAL, HK_SPECIAL, HK_SUPER = 1, 2, 3
local FLAGS = { { "normal", 0 }, { "Krit", 1 }, { "Blockiert", 2 }, { "Ausgewichen", 4 } }
local ARENAS = { "Land", "Wasser", "Luft" }
local QUALITY = { { "Auto", nil }, { "Q0", 0 }, { "Q1", 1 }, { "Q2", 2 } } :: { { any } }
local BUBBLE_IMPACT = 1.6 -- Sekunden Ausholen der Bubble-Attacke im Labor
local TEMPOS = { 1, 0.5, 0.25, 0.1 }
local CAMS = { "Battle", "Beide", "Angreifer", "Ziel", "Oben" }
local FRAME = 1 / 60
-- Galerie: Bausteine mit mehreren Arten und Argumente für die Einzelvorschau
local BLOCK_VARIANTS: { [string]: { string } } = {
	beam = { "energy", "laser", "void", "water", "rail" },
	breath = { "fire", "frost", "poison" },
}
local BLOCK_ARGS: { [string]: string } = { missiles = "4", blades = "3", slash = "3", sparks = "3" }
local GROUP_ORDER = { charge = 1, travel = 2, impact = 3, after = 4, hit = 5 }

local REF_A, REF_TARGET, REF_B = 1, 2, 3

local mounted = false
local gui: ScreenGui? = nil
local hidden: { ScreenGui } = {}

--- Andere Oberflächen ausblenden, solange das Labor offen ist (und danach wiederherstellen).
local function hideHud(on: boolean)
	if on then
		for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Name ~= "AttackFxScreen" and g.Name ~= "DinosaurrTools_Attacks" and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	else
		for _, g in hidden do
			if g.Parent ~= nil then
				g.Enabled = true
			end
		end
		table.clear(hidden)
	end
end
local status: { [string]: string } = {}

local function lazy(name: string): any
	local ok, m = pcall(function()
		return require(script.Parent:WaitForChild(name, 5) :: ModuleScript)
	end)
	return if ok then m else nil
end

local function anim(): any
	local ok, m = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Animations") :: ModuleScript)
	end)
	return if ok then m else nil
end

local function attacks(): any
	local A = anim()
	local ok, m = pcall(function()
		return require(game:GetService("ReplicatedStorage").Shared.Animations:WaitForChild("Attacks") :: ModuleScript)
	end)
	return if ok and A then m else nil
end

local function rulesNow(): number
	local ok, t = pcall(function()
		return Util.loadShared("Battle").Rules.now()
	end)
	return if ok and type(t) == "number" then t else Workspace:GetServerTimeNow()
end

--- Angriffs-Uhr (fehlt sie, läuft das Labor mit echter Zeit und ohne Zeitlupe).
local function clock(): any
	local A = anim()
	return if A then A.Clock else nil
end

local function now(): number
	local C = clock()
	return if C then C.now() else os.clock()
end

local function after(seconds: number, fn: () -> ())
	local C = clock()
	if C then
		C.delay(seconds, fn)
	else
		task.delay(seconds, fn)
	end
end

local function superWindup(id: string?): number
	local ok, t = pcall(function()
		local cfg = Util.Config.Battle.super
		return cfg.windupSeconds + (if id and (id == "Aureon" or id == "Malgrath") then cfg.godlySceneSeconds else 0)
	end)
	return if ok and type(t) == "number" then t else 1.2
end

--------------------------------------------------------------------------------------------- Schnellprüfung
--[[
	Prüft einen Eintrag: Modell bauen, Attack / Special / Super durchrechnen. Rückgabe Statustext ("ok" oder Befund).
]]
function AttackLab.checkOne(id: string): string
	local A = attacks()
	local Anims = anim()
	if A == nil or Anims == nil or type(Anims.simulate) ~= "function" then
		return "! Animations/Attacks fehlen"
	end
	local DinoBuilder = Util.loadShared("Modules", "DinoBuilder")
	local ok, built = pcall(DinoBuilder.build, id, { variant = "None", scale = 1, animated = true, anchored = true, nameplate = false })
	if not ok or typeof(built) ~= "Instance" then
		return "! kein Modell: " .. tostring(built)
	end
	local model: Model = built
	local problems = {}
	for _, clip in { "Attack", "Special", "Super" } do
		local part = A.part(id, clip) or {}
		local want = math.clamp(math.floor(tonumber(part.hits) or 1), 1, 4)
		local impactAt = if clip == "Attack" then nil elseif clip == "Super" then superWindup(id) else BUBBLE_IMPACT
		local res = Anims.simulate(model, clip, { impactTime = impactAt }, 1 / 60)
		if not res.ok then
			table.insert(problems, clip .. ": " .. tostring(res.err))
			continue
		end
		local hits = {}
		for _, m in res.markers do
			if string.sub(m.name, 1, 6) == "Impact" then
				table.insert(hits, m)
			end
		end
		if A.has(id) and #hits ~= want then
			table.insert(problems, `{clip} Marker {#hits}/{want}`)
		end
		if impactAt and hits[1] and math.abs(hits[1].t - impactAt) > 0.05 then
			table.insert(problems, string.format("%s Einschlag %.2f statt %.2f s", clip, hits[1].t, impactAt))
		end
		if #hits == 0 then
			table.insert(problems, clip .. " ohne Impact")
		end
	end
	if not A.has(id) then
		table.insert(problems, "kein Rezept")
	end
	model:Destroy()
	return if #problems == 0 then "ok" else "! " .. table.concat(problems, "; ")
end

--- Alle Einträge prüfen. Rückgabe { total, ok, findings = { [id] = text } }.
function AttackLab.checkAll(onProgress: ((number, number, string, string) -> ())?): { [string]: any }
	local A = attacks()
	local report = { total = 0, ok = 0, findings = {} :: { [string]: string } }
	if A == nil then
		report.findings["*"] = "Attacks fehlt"
		return report
	end
	local ids = A.ids()
	for i, id in ids do
		local text = AttackLab.checkOne(id)
		status[id] = text
		report.total += 1
		if text == "ok" then
			report.ok += 1
		else
			report.findings[id] = text
		end
		if onProgress then
			pcall(onProgress, i, #ids, id, text)
		end
		if i % 4 == 0 then
			task.wait()
		end
	end
	return report
end

--------------------------------------------------------------------------------------------- Test-Arena
local lab: any = nil -- { arena, state, strikeState, arenaType, ids = {a, b, target}, boss, flag }

-- Wiedergabe: Tempo, Schleife, Sprung zu einer Stelle, letzte Aktion (zum Wiederholen)
local transport = {
	tempo = 1,
	loop = false,
	token = 0,
	startedAt = 0,
	length = 2,
	seek = nil :: number?,
	replay = nil :: (() -> ())?,
	peak = 0,
	label = "",
}

--- Beginn einer Aktion (Angriff oder einzelner Baustein): merken, Schleife planen.
local function begin(label: string, length: number, replay: () -> ())
	transport.token += 1
	local token = transport.token
	transport.replay = replay
	transport.length = length
	transport.label = label
	transport.startedAt = now()
	transport.peak = 0
	after(length, function()
		if transport.loop and transport.token == token and transport.seek == nil and lab ~= nil and lab.arena ~= nil then
			replay()
		end
	end)
end

--- Uhr-Sekunden seit dem Beginn der letzten Aktion.
local function actionTime(): number
	return if transport.replay then now() - transport.startedAt else 0
end

local function closeArena()
	if lab and lab.arena then
		local Strikes = lazy("Strikes")
		if Strikes then
			pcall(Strikes.flushAll, lab)
		end
		pcall(lab.arena.destroy, lab.arena)
		lab.arena = nil
	end
end

local function unitsFor(): { any }
	local units = { { ref = REF_A, side = 1, slot = 1, isYou = true } }
	if lab.ids.b then
		table.insert(units, { ref = REF_B, side = 1, slot = 2, isYou = false })
	end
	table.insert(units, { ref = REF_TARGET, side = 2, slot = 1, isYou = false })
	return units
end

local function dinoEntry(id: string, boss: boolean): any
	local A = attacks()
	return {
		id = id,
		variant = "None",
		level = 30,
		rarity = if A then A.rarity(id) else nil,
		boss = if boss then {} else nil,
	}
end

local function rebuild()
	local Arena = lazy("Arena")
	if Arena == nil or lab == nil then
		return
	end
	closeArena()
	local ok, arena = pcall(Arena.new, { arenaType = lab.arenaType, yourSide = 1, yourRef = nil, lowQuality = false })
	if not ok then
		warn("[AttackLab] Arena: " .. tostring(arena))
		return
	end
	lab.arena = arena
	lab.strikeState = nil
	local units = unitsFor()
	arena:setUnits(units)
	lab.state = { units = {}, order = {} }
	for _, u in units do
		local unit = { ref = u.ref, side = u.side, onField = true, defeated = false }
		lab.state.units[u.ref] = unit
		table.insert(lab.state.order, unit)
	end
	arena:spawn(REF_A, 1, dinoEntry(lab.ids.a, lab.boss), 1)
	if lab.ids.b then
		arena:spawn(REF_B, 1, dinoEntry(lab.ids.b, lab.boss), 1)
	end
	arena:spawn(REF_TARGET, 2, dinoEntry(lab.ids.target, false), 1)
	transport.replay = nil
	if lab.cam and lab.cam ~= "Battle" then
		-- gewählte Kamera nach dem Neuaufbau wieder einstellen (Modelle stehen erst nach dem Spawn)
		task.defer(function()
			AttackLab.camera(lab.cam)
		end)
	end
end

--[[
	Kamera-Voreinstellung der Test-Arena: "Kampf" (wie im Kampf), "Beide" (Angreifer und Ziel von der Seite),
	"Angreifer", "Ziel", "Oben". Die Arena führt ihre Kamera weich dorthin.
]]
function AttackLab.camera(name: string)
	if lab == nil or lab.arena == nil then
		return
	end
	local arena = lab.arena
	lab.cam = name
	pcall(arena._fitCamera, arena) -- Grundstellung (auch Ausgangspunkt für die Seite, auf der die Kamera steht)
	local a, t = arena.actors[REF_A], arena.actors[REF_TARGET]
	if name == "Battle" or a == nil or t == nil or typeof(arena.cameraTarget) ~= "CFrame" then
		return
	end
	local pa = a.basePivot.Position + Vector3.new(0, a.size.Y * 0.5, 0)
	local pt = t.basePivot.Position + Vector3.new(0, t.size.Y * 0.5, 0)
	local axis = Vector3.new(pt.X - pa.X, 0, pt.Z - pa.Z)
	local dir = if axis.Magnitude > 0.01 then axis.Unit else Vector3.xAxis
	local mid = (pa + pt) * 0.5
	local side = dir:Cross(Vector3.yAxis)
	if (arena.cameraTarget.Position - mid):Dot(side) < 0 then
		side = -side
	end
	local fov = math.rad(Workspace.CurrentCamera.FieldOfView)
	local function fit(extent: number): number
		return extent * 0.5 / math.tan(fov * 0.5) * 1.25
	end
	local span = axis.Magnitude + (a.size.Z + t.size.Z) * 0.5
	local focus: Vector3, eye: Vector3
	if name == "Beide" then
		focus = mid
		eye = mid + side * fit(math.max(span, a.size.Y * 1.6, t.size.Y * 1.6)) + Vector3.new(0, span * 0.1, 0)
	elseif name == "Angreifer" then
		focus = pa
		eye = pa + (side * 0.8 + dir * 0.6).Unit * fit(math.max(a.size.Z, a.size.Y) * 1.4) + Vector3.new(0, a.size.Y * 0.2, 0)
	elseif name == "Ziel" then
		focus = pt
		eye = pt + (side * 0.8 - dir * 0.6).Unit * fit(math.max(t.size.Z, t.size.Y) * 1.6) + Vector3.new(0, t.size.Y * 0.2, 0)
	else
		focus = mid
		eye = mid + Vector3.new(0, fit(span * 1.2), 0) + side * 0.5
	end
	arena.cameraTarget = CFrame.lookAt(eye, focus)
	arena.cameraFocus = focus
end

--- Spielt einen Angriff ("Attack", "Special", "Super") mit allen Angreifern im Labor. report(text) bekommt Zeiten.
local function playAction(clip: string, report: (string) -> ())
	local Strikes = lazy("Strikes")
	if lab == nil or lab.arena == nil or Strikes == nil then
		return
	end
	local arena = lab.arena
	local flags = lab.flag
	local dodged = bit32.band(flags, 4) ~= 0
	local started = now()
	local length = if clip == "Attack" then 1.7 else (if clip == "Super" then math.max(superWindup(lab.ids.a), superWindup(lab.ids.b)) else BUBBLE_IMPACT) + 2.2
	begin(clip, length, function()
		playAction(clip, report)
	end)
	local attackers = { REF_A }
	if lab.ids.b then
		table.insert(attackers, REF_B)
	end
	for _, ref in attackers do
		local function show()
			if not dodged then
				pcall(arena.play, arena, REF_TARGET, "Hit")
			end
			report(string.format("%s: Treffer nach %.2f s", if ref == REF_A then lab.ids.a else lab.ids.b, now() - started))
		end
		if clip == "Attack" then
			Strikes.onHit(lab, ref, REF_TARGET, HK_NORMAL, flags, show)
		else
			local isSuper = clip == "Super"
			local impactIn = if isSuper then superWindup(if ref == REF_A then lab.ids.a else lab.ids.b) else BUBBLE_IMPACT
			local impactAt = rulesNow() + impactIn
			if isSuper then
				Strikes.onComboStart(lab, ref, true, impactAt)
			else
				-- wie im Kampf: ComboStart ohne Zeit, gleich danach Pattern/BlockWarning mit der Einschlag-Zeit
				Strikes.onComboStart(lab, ref, false, 0)
				Strikes.setImpact(lab, ref, impactAt)
			end
			after(impactIn, function()
				if lab == nil or lab.arena ~= arena then
					return
				end
				Strikes.onSpecial(lab, ref, isSuper, function()
					pcall(arena.impact, arena, REF_TARGET, Color3.fromRGB(255, 220, 140), if isSuper then 1.4 else 1)
				end)
				Strikes.onHit(lab, ref, REF_TARGET, if isSuper then HK_SUPER else HK_SPECIAL, flags, show)
			end)
		end
	end
end

--------------------------------------------------------------------------------------------- Wiedergabe
function AttackLab.setTempo(k: number)
	transport.tempo = math.clamp(k, 0.05, 1)
	local C = clock()
	if C and transport.seek == nil then
		C.setScale(transport.tempo)
	end
end

function AttackLab.pause(on: boolean?)
	local C = clock()
	if C then
		C.setPaused(if on == nil then not C.paused() else on)
	end
end

function AttackLab.isPaused(): boolean
	local C = clock()
	return C ~= nil and C.paused()
end

--- Pause und `count` Bilder (1/60 s) weiter.
function AttackLab.stepFrame(count: number?)
	local C = clock()
	if C == nil then
		return
	end
	C.setPaused(true)
	for _ = 1, math.max(count or 1, 1) do
		C.advance(FRAME)
	end
end

--[[
	Zu einer Stelle der letzten Aktion springen (Sekunden seit ihrem Beginn): die Aktion startet neu, läuft mit
	Tempo 1 bis dorthin und hält an. Rückwärts rechnen geht nicht (Partikel), deshalb dauert es so lange wie t.
]]
function AttackLab.seek(t: number)
	local C = clock()
	local replay = transport.replay
	if C == nil or replay == nil or lab == nil or lab.arena == nil then
		return
	end
	C.setPaused(false)
	C.setScale(1)
	replay()
	transport.seek = math.max(t, 0)
end

function AttackLab.setLoop(on: boolean)
	transport.loop = on
	if on and transport.replay and actionTime() > transport.length then
		transport.replay()
	end
end

--- Sprung-Ziel erreicht? Dann anhalten und das eingestellte Tempo zurückgeben (läuft je Uhr-Schritt).
local function watchSeek()
	local target = transport.seek
	if target ~= nil and actionTime() >= target - FRAME * 0.5 then
		transport.seek = nil
		local C = clock()
		if C then
			C.setPaused(true)
			C.setScale(transport.tempo)
		end
	end
end

--------------------------------------------------------------------------------------------- Galerie der Bausteine
--- Liste der Einträge für die Galerie: { { entry = "beam:void", name = "beam", arg = "void", group, template } }.
function AttackLab.blockList(): { any }
	local Blocks = lazy("AttackFxBlocks")
	local out = {}
	if Blocks == nil then
		return out
	end
	local function add(name: string, group: string)
		local template = (Blocks.TEMPLATE and Blocks.TEMPLATE[name]) or ""
		local variants = BLOCK_VARIANTS[name]
		if variants then
			for _, arg in variants do
				table.insert(out, { entry = name .. ":" .. arg, name = name, arg = arg, group = group, template = template })
			end
		else
			table.insert(out, { entry = name, name = name, arg = BLOCK_ARGS[name], group = group, template = template })
		end
	end
	for name, group in Blocks.GROUP do
		add(name, group)
	end
	for name in Blocks.HIT_KIND or {} do
		add(name, "hit")
	end
	table.sort(out, function(x, y)
		local gx, gy = GROUP_ORDER[x.group] or 9, GROUP_ORDER[y.group] or 9
		if gx ~= gy then
			return gx < gy
		end
		return x.entry < y.entry
	end)
	return out
end

--- Einen Baustein allein spielen ("name" oder "name:arg"), in den Farben des gewählten Dinos. Fehlertext oder nil.
function AttackLab.playBlock(entry: string): string?
	local Blocks = lazy("AttackFxBlocks")
	if lab == nil or lab.arena == nil or Blocks == nil then
		return "Labor nicht offen (erst einen Dino wählen)"
	end
	local arena = lab.arena
	local fx = arena.fx
	local actor, target = arena.actors[REF_A], arena.actors[REF_TARGET]
	local name, arg = string.match(entry, "^([%w_]+):?(.*)$")
	if fx == nil or actor == nil or target == nil or name == nil or type(Blocks[name]) ~= "function" then
		return "Baustein oder Akteure fehlen"
	end
	local A = attacks()
	local rec = if A then A.get(lab.ids.a) else nil
	local part = (rec and rec.bubble) or { color = "fire", color2 = "gold" }
	local tier = if A then A.fxTier(lab.ids.a, lab.boss) else 4
	local group = Blocks.GROUP[name]
	local dur = if group == "charge" then 1.2 else (Blocks.TRAVEL_TIME[name] or 0.4)
	begin(entry, dur + 1.6, function()
		AttackLab.playBlock(entry)
	end)
	local run = fx:_run(REF_A)
	local ctx = fx:_ctx(REF_A, actor, target, part, tier, 1, run)
	ctx.dur = dur
	local ok, err = pcall(Blocks[name], ctx, if arg ~= "" then arg else BLOCK_ARGS[name])
	return if ok then nil else tostring(err)
end

--------------------------------------------------------------------------------------------- Messwerte
--- Zählt die lebenden Effekt-Objekte der Test-Arena. Rückgabe { objects, parts, emitters, beams, lights }.
function AttackLab.metrics(): { [string]: number }
	local m = { objects = 0, parts = 0, emitters = 0, beams = 0, lights = 0, t = actionTime(), peak = transport.peak }
	local fx = lab and lab.arena and lab.arena.fx
	if fx == nil then
		return m
	end
	local function count(inst: Instance)
		m.objects += 1
		if inst:IsA("BasePart") then
			m.parts += 1
		elseif inst:IsA("ParticleEmitter") then
			m.emitters += 1
		elseif inst:IsA("Beam") or inst:IsA("Trail") then
			m.beams += 1
		elseif inst:IsA("Light") then
			m.lights += 1
		end
	end
	for _, run in fx.runs do
		for _, inst in run.items do
			if inst.Parent ~= nil then
				count(inst)
				for _, d in inst:GetDescendants() do
					count(d)
				end
			end
		end
	end
	transport.peak = math.max(transport.peak, m.objects)
	m.peak = transport.peak
	return m
end

--- Jeden Effekt-Baustein einmal in der Labor-Arena spielen (Qualität 2 und 0). Rückgabe { ran, errors = { … } }.
function AttackLab.checkBlocks(): { [string]: any }
	local out = { ran = 0, errors = {} :: { string } }
	local Fx = lazy("AttackFx")
	local Blocks = lazy("AttackFxBlocks")
	if lab == nil or lab.arena == nil or Fx == nil or Blocks == nil then
		table.insert(out.errors, "Labor nicht offen oder Module fehlen")
		return out
	end
	local arena = lab.arena
	local fx = arena.fx
	local actor, target = arena.actors[REF_A], arena.actors[REF_TARGET]
	if fx == nil or actor == nil or target == nil then
		table.insert(out.errors, "keine Akteure / kein arena.fx")
		return out
	end
	-- mit laufender Uhr und Tempo 1 prüfen (sonst räumen die Bausteine nicht auf)
	local C = clock()
	if C then
		C.setPaused(false)
		C.setScale(1)
	end
	transport.loop = false
	local entries = AttackLab.blockList()
	local conn = LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError then
			if string.find(msg, "AttackFx", 1, true) then
				table.insert(out.errors, msg)
			end
		end
	end)
	for _, q in { 2, 0 } do
		Fx.forceQuality = q
		for _, item in entries do
			local run = fx:_run(REF_A)
			local ctx = fx:_ctx(REF_A, actor, target, { color = "fire", color2 = "gold", source = "mouth" }, 5, 1, run)
			ctx.dur = 0.4
			local ok, err = pcall(Blocks[item.name], ctx, item.arg)
			out.ran += 1
			if not ok then
				table.insert(out.errors, `{item.entry} (Q{q}): {tostring(err)}`)
			end
			task.wait(0.12)
		end
		task.wait(0.8)
		fx:cancel(REF_A)
	end
	-- nach dem Abbruch darf nichts mehr leben
	local left = AttackLab.metrics().objects
	if left > 0 then
		table.insert(out.errors, `nach Abbruch noch {left} Effekt-Objekte`)
	end
	Fx.forceQuality = nil
	if C then
		C.setScale(transport.tempo)
	end
	conn:Disconnect()
	return out
end

--------------------------------------------------------------------------------------------- Oberfläche
local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	for _, c in children or {} do
		c.Parent = inst
	end
	return inst
end

local function corner(r: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function button(text: string, size: UDim2, onClick: () -> ()): TextButton
	local b: TextButton = make("TextButton", {
		Size = size,
		BackgroundColor3 = Color3.fromRGB(52, 58, 72),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Text = text,
		AutoButtonColor = true,
	}, { corner(6) })
	b.Activated:Connect(onClick)
	return b
end

local function buildGui()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screen: ScreenGui = make("ScreenGui", {
		Name = "AttackLab",
		ResetOnSpawn = false,
		DisplayOrder = 12,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	gui = screen

	local panel: Frame = make("Frame", {
		Name = "Panel",
		Visible = false,
		Position = UDim2.new(0, 12, 0, 60),
		Size = UDim2.new(0, 380, 1, -120),
		BackgroundColor3 = Color3.fromRGB(24, 27, 34),
		BackgroundTransparency = 0.08,
		Parent = screen,
	}, { corner(10), make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })

	local layout = make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	layout.Parent = panel

	make("TextLabel", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = "Angriffs-Labor (nur Studio)",
		TextColor3 = Color3.fromRGB(255, 214, 120),
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})

	local search: TextBox = make("TextBox", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = Color3.fromRGB(38, 42, 52),
		TextColor3 = Color3.new(1, 1, 1),
		PlaceholderText = "Suchen …",
		Text = "",
		Font = Enum.Font.Gotham,
		TextSize = 14,
		ClearTextOnFocus = false,
		Parent = panel,
	}, { corner(6) })

	local function row(order: number): Frame
		return make("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			Parent = panel,
		}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
	end

	local info: TextLabel = make("TextLabel", {
		LayoutOrder = 8,
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundTransparency = 1,
		Text = "Dino wählen.",
		TextColor3 = Color3.fromRGB(210, 215, 225),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})

	local function say(text: string)
		info.Text = text
	end

	local r1 = row(3)
	local selected: string? = nil
	local function needLab(): boolean
		if lab == nil or lab.arena == nil then
			say("Erst einen Dino in der Liste wählen.")
			return false
		end
		return true
	end
	local lines = {}
	local function report(text: string)
		table.insert(lines, text)
		while #lines > 3 do
			table.remove(lines, 1)
		end
		say(table.concat(lines, "\n"))
	end
	for _, entry in { { "Normal", "Attack" }, { "Bubble", "Special" }, { "Super", "Super" } } do
		button(entry[1], UDim2.new(1 / 3, -4, 1, 0), function()
			if needLab() then
				table.clear(lines)
				playAction(entry[2], report)
			end
		end).Parent = r1
	end

	local flagIndex, arenaIndex, qualityIndex = 1, 1, 1
	local r2 = row(4)
	local flagBtn, arenaBtn, qualityBtn, bossBtn
	flagBtn = button("Treffer: normal", UDim2.new(0.32, -4, 1, 0), function()
		flagIndex = flagIndex % #FLAGS + 1
		flagBtn.Text = "Treffer: " .. FLAGS[flagIndex][1]
		if lab then
			lab.flag = FLAGS[flagIndex][2]
		end
	end)
	flagBtn.Parent = r2
	arenaBtn = button("Arena: Land", UDim2.new(0.26, -4, 1, 0), function()
		arenaIndex = arenaIndex % #ARENAS + 1
		arenaBtn.Text = "Arena: " .. ARENAS[arenaIndex]
		if lab then
			lab.arenaType = ARENAS[arenaIndex]
			rebuild()
		end
	end)
	arenaBtn.Parent = r2
	qualityBtn = button("Effekte: Auto", UDim2.new(0.24, -4, 1, 0), function()
		qualityIndex = qualityIndex % #QUALITY + 1
		qualityBtn.Text = "Effekte: " .. QUALITY[qualityIndex][1]
		local Fx = lazy("AttackFx")
		if Fx then
			Fx.forceQuality = QUALITY[qualityIndex][2]
		end
	end)
	qualityBtn.Parent = r2
	bossBtn = button("Boss: aus", UDim2.new(0.18, 0, 1, 0), function()
		if lab then
			lab.boss = not lab.boss
			bossBtn.Text = if lab.boss then "Boss: an" else "Boss: aus"
			rebuild()
		end
	end)
	bossBtn.Parent = r2

	local r3 = row(5)
	local compareBtn, targetBtn, checkBtn
	compareBtn = button("Vergleich: –", UDim2.new(0.36, -4, 1, 0), function()
		if not needLab() then
			return
		end
		if lab.ids.b == nil and selected and selected ~= lab.ids.a then
			lab.ids.b = selected
		elseif lab.ids.b == nil then
			say("Vergleich: zuerst Dino A wählen, dann einen zweiten in der Liste anklicken und hier drücken.")
			return
		else
			lab.ids.b = nil
		end
		compareBtn.Text = "Vergleich: " .. (lab.ids.b or "–")
		rebuild()
	end)
	compareBtn.Parent = r3
	targetBtn = button("Ziel: Iguanodon", UDim2.new(0.36, -4, 1, 0), function()
		if needLab() and selected then
			lab.ids.target = selected
			targetBtn.Text = "Ziel: " .. selected
			rebuild()
		end
	end)
	targetBtn.Parent = r3

	-- Wiedergabe: Tempo, Pause, Bild zurück / vor, Schleife
	local r4 = row(6)
	local tempoIndex = 1
	local tempoBtn, pauseBtn, loopBtn, camBtn, modeBtn, stopBtn
	local function tempoText(): string
		return "Tempo " .. string.gsub(tostring(TEMPOS[tempoIndex]), "%.", ",") .. "×"
	end
	local function nextTempo()
		tempoIndex = tempoIndex % #TEMPOS + 1
		AttackLab.setTempo(TEMPOS[tempoIndex])
		tempoBtn.Text = tempoText()
	end
	local function togglePause()
		AttackLab.pause()
		pauseBtn.Text = if AttackLab.isPaused() then "Weiter" else "Pause"
	end
	local function frameForward()
		AttackLab.stepFrame(1)
		pauseBtn.Text = "Weiter"
	end
	local function frameBack()
		if transport.replay == nil then
			say("Erst einen Angriff oder Baustein spielen.")
			return
		end
		AttackLab.seek(actionTime() - FRAME)
		pauseBtn.Text = "Weiter"
	end
	local function toggleLoop()
		AttackLab.setLoop(not transport.loop)
		loopBtn.Text = if transport.loop then "Schleife: an" else "Schleife: aus"
	end
	tempoBtn = button(tempoText(), UDim2.new(0.22, -5, 1, 0), nextTempo)
	tempoBtn.Parent = r4
	pauseBtn = button("Pause", UDim2.new(0.17, -5, 1, 0), togglePause)
	pauseBtn.Parent = r4
	button("◀ Bild", UDim2.new(0.17, -5, 1, 0), frameBack).Parent = r4
	button("Bild ▶", UDim2.new(0.17, -5, 1, 0), frameForward).Parent = r4
	loopBtn = button("Schleife: aus", UDim2.new(0.27, 0, 1, 0), toggleLoop)
	loopBtn.Parent = r4

	-- Kamera, Liste (Dinos / Bausteine), Hit-Stop
	local r5 = row(7)
	local camIndex = 1
	local mode = "dinos"
	local function nextCam()
		if needLab() then
			camIndex = camIndex % #CAMS + 1
			AttackLab.camera(CAMS[camIndex])
			camBtn.Text = "Kamera: " .. CAMS[camIndex]
		end
	end
	camBtn = button("Kamera: Kampf", UDim2.new(0.36, -4, 1, 0), nextCam)
	camBtn.Parent = r5
	local applyFilter: () -> ()
	modeBtn = button("Liste: Dinos", UDim2.new(0.34, -4, 1, 0), function()
		mode = if mode == "dinos" then "blocks" else "dinos"
		modeBtn.Text = if mode == "dinos" then "Liste: Dinos" else "Liste: Bausteine"
		applyFilter()
	end)
	modeBtn.Parent = r5
	stopBtn = button("Hit-Stop: an", UDim2.new(0.3, 0, 1, 0), function()
		local Fx = lazy("AttackFx")
		if Fx then
			Fx.hitStop = not Fx.hitStop
			stopBtn.Text = if Fx.hitStop then "Hit-Stop: an" else "Hit-Stop: aus"
		end
	end)
	stopBtn.Parent = r5

	local metricsLabel: TextLabel = make("TextLabel", {
		LayoutOrder = 9,
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = Color3.fromRGB(150, 200, 255),
		Font = Enum.Font.Code,
		TextSize = 11,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = panel,
	})

	local list: ScrollingFrame = make("ScrollingFrame", {
		LayoutOrder = 10,
		Size = UDim2.new(1, 0, 1, -358),
		BackgroundColor3 = Color3.fromRGB(30, 33, 41),
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { corner(6), make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
	info.Parent = panel

	local rows: { [string]: TextButton } = {}
	local function label(id: string): string
		local A = attacks()
		local rar = if A then (A.rarity(id) or "?") else "?"
		local tier = if A then A.tier(id, false) else 0
		local hy = if A and A.isHybrid(id) then " H" else ""
		local st = status[id] or "–"
		return string.format("%-20s %-10s S%d%s   %s", id, rar, tier, hy, st)
	end
	local function refreshRow(id: string)
		local b = rows[id]
		if b then
			b.Text = label(id)
			local st = status[id]
			b.TextColor3 = if st == nil then Color3.fromRGB(220, 224, 232)
				elseif st == "ok" then Color3.fromRGB(140, 230, 150)
				else Color3.fromRGB(255, 150, 130)
		end
	end

	local function select(id: string)
		selected = id
		for other, b in rows do
			b.BackgroundColor3 = if other == id then Color3.fromRGB(70, 82, 110) else Color3.fromRGB(38, 42, 52)
		end
		if lab == nil then
			lab = { arenaType = ARENAS[arenaIndex], ids = { a = id, target = "Iguanodon" }, boss = false, flag = FLAGS[flagIndex][2] }
		elseif lab.ids.b ~= nil then
			-- im Vergleich: Klick wählt nur aus (Knopf "Vergleich" übernimmt)
			say(`Ausgewählt: {id}. "Vergleich" ersetzt B, "Ziel" setzt das Ziel.`)
			return
		else
			lab.ids.a = id
		end
		rebuild()
		local A = attacks()
		local rec = if A then A.get(id) else nil
		local text = id
		if rec and rec.bubble then
			text ..= "\nBubble: " .. table.concat(rec.bubble.fx or {}, ", ")
		end
		status[id] = status[id] or AttackLab.checkOne(id)
		refreshRow(id)
		say(text .. "\nStatus: " .. status[id])
	end

	local A = attacks()
	local ids = if A then A.ids() else {}
	for i, id in ids do
		local b: TextButton = make("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1, -8, 0, 22),
			BackgroundColor3 = Color3.fromRGB(38, 42, 52),
			BorderSizePixel = 0,
			Font = Enum.Font.Code,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
			Parent = list,
		})
		rows[id] = b
		refreshRow(id)
		b.Activated:Connect(function()
			select(id)
		end)
	end
	-- Galerie: eine Zeile je Baustein (Gruppe, Vorlage); Klick spielt ihn allein
	local blockRows: { [string]: TextButton } = {}
	for i, item in AttackLab.blockList() do
		local b: TextButton = make("TextButton", {
			LayoutOrder = 1000 + i,
			Size = UDim2.new(1, -8, 0, 22),
			BackgroundColor3 = Color3.fromRGB(38, 42, 52),
			BorderSizePixel = 0,
			Font = Enum.Font.Code,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(220, 224, 232),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format("%-16s %-7s %s", item.entry, item.group, item.template),
			Visible = false,
			Parent = list,
		})
		blockRows[item.entry] = b
		b.Activated:Connect(function()
			if not needLab() then
				return
			end
			for other, row in blockRows do
				row.BackgroundColor3 = if other == item.entry then Color3.fromRGB(70, 82, 110) else Color3.fromRGB(38, 42, 52)
			end
			local err = AttackLab.playBlock(item.entry)
			say(if err then `{item.entry}: Fehler – {err}` else `Baustein {item.entry} ({item.group})\nVorlage: {if item.template ~= "" then item.template else "–"}`)
		end)
	end
	applyFilter = function()
		local q = string.lower(search.Text)
		for id, b in rows do
			b.Visible = mode == "dinos" and (q == "" or string.find(string.lower(id), q, 1, true) ~= nil)
		end
		for entry, b in blockRows do
			b.Visible = mode == "blocks" and (q == "" or string.find(string.lower(entry), q, 1, true) ~= nil)
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(applyFilter)

	-- Messwerte (viermal je Sekunde, nur solange das Labor offen ist)
	local frames, lastShown, fps = 0, os.clock(), 60
	RunService.Heartbeat:Connect(function()
		frames += 1
		local t = os.clock()
		if t - lastShown < 0.25 then
			return
		end
		fps = frames / (t - lastShown)
		frames, lastShown = 0, t
		if not panel.Visible then
			return
		end
		local m = AttackLab.metrics()
		local Fx = lazy("AttackFx")
		local stats = (Fx and Fx.stats) or { blocks = 0, holds = 0 }
		metricsLabel.Text = string.format(
			"%s  t=%.3f s (Bild %d)  %s%s\nObjekte %d (Spitze %d): Teile %d, Partikel %d, Linien %d  |  Bausteine %d  Hit-Stops %d  |  %d FPS",
			if transport.label ~= "" then transport.label else "–",
			m.t,
			math.floor(m.t * 60 + 0.5),
			tempoText(),
			if AttackLab.isPaused() then "  PAUSE" else "",
			m.objects,
			m.peak,
			m.parts,
			m.emitters,
			m.beams,
			stats.blocks,
			stats.holds,
			math.floor(fps + 0.5)
		)
		if transport.seek == nil and pauseBtn.Text ~= (if AttackLab.isPaused() then "Weiter" else "Pause") then
			pauseBtn.Text = if AttackLab.isPaused() then "Weiter" else "Pause"
		end
	end)
	local C = clock()
	if C then
		C.listen(watchSeek)
	end

	-- Tasten (nur bei offenem Labor, nicht beim Tippen im Suchfeld)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not panel.Visible or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Space then
			togglePause()
		elseif key == Enum.KeyCode.Period then
			frameForward()
		elseif key == Enum.KeyCode.Comma then
			frameBack()
		elseif key == Enum.KeyCode.L then
			toggleLoop()
		elseif key == Enum.KeyCode.T then
			nextTempo()
		elseif key == Enum.KeyCode.K then
			nextCam()
		elseif key == Enum.KeyCode.One or key == Enum.KeyCode.Two or key == Enum.KeyCode.Three then
			if needLab() then
				table.clear(lines)
				playAction(if key == Enum.KeyCode.One then "Attack" elseif key == Enum.KeyCode.Two then "Special" else "Super", report)
			end
		end
	end)

	checkBtn = button("Alle prüfen", UDim2.new(0.28, 0, 1, 0), function()
		checkBtn.Active = false
		task.spawn(function()
			local rep = AttackLab.checkAll(function(i: number, n: number, id: string, _text: string)
				refreshRow(id)
				if i % 10 == 0 or i == n then
					say(string.format("Prüfe … %d/%d", i, n))
				end
			end)
			local text = string.format("Animationen: %d/%d ok.", rep.ok, rep.total)
			if lab and lab.arena then
				local b = AttackLab.checkBlocks()
				text ..= string.format(" Bausteine: %d gespielt, %d Fehler.", b.ran, #b.errors)
				for _, e in b.errors do
					warn("[AttackLab] " .. e)
				end
			end
			for id, f in rep.findings do
				warn(`[AttackLab] {id}: {f}`)
			end
			say(text)
			checkBtn.Active = true
		end)
	end)
	checkBtn.Parent = r3

	local toggle = button("Angriffe", UDim2.new(0, 96, 0, 30), function()
		local busy = AttackLab.isBusy and AttackLab.isBusy()
		if not panel.Visible and busy then
			say("Während eines Kampfes gesperrt.")
			return
		end
		panel.Visible = not panel.Visible
		screen.DisplayOrder = if panel.Visible then 60 else 12
		hideHud(panel.Visible)
		if not panel.Visible then
			closeArena()
			lab = nil
			local Fx = lazy("AttackFx")
			if Fx then
				Fx.forceQuality = nil
				Fx.hitStop = true
			end
			-- Uhr zurück auf Spielbetrieb (Tempo 1, keine Pause), Schleife aus
			transport.loop = false
			transport.seek = nil
			transport.replay = nil
			transport.tempo = 1
			local Cl = clock()
			if Cl then
				Cl.reset()
			end
			tempoIndex = 1
			tempoBtn.Text = tempoText()
			pauseBtn.Text = "Pause"
			loopBtn.Text = "Schleife: aus"
			stopBtn.Text = "Hit-Stop: an"
		end
	end)
	local mount = require(script.Parent.Parent.Parent.UI.StudioTools)
	mount(toggle, panel, "Attacks")

	screen.Parent = playerGui
end

--[[
	Nur in Studio: Knopf und Labor einhängen. opts.isBusy() -> true, solange eine Kampf-Ansicht offen ist.
]]
function AttackLab.mount(opts: { isBusy: (() -> boolean)? }?)
	if mounted or not RunService:IsStudio() or Players.LocalPlayer == nil then
		return
	end
	mounted = true
	AttackLab.isBusy = if opts then opts.isBusy else nil
	local ok, err = pcall(buildGui)
	if not ok then
		warn("[AttackLab] " .. tostring(err))
	end
end

--- Öffentliche Helfer für Tests aus der Befehlszeile.
AttackLab.isBusy = nil :: (() -> boolean)?
AttackLab.status = status
function AttackLab.open(id: string, compareId: string?, arenaType: string?)
	closeArena() -- alte Test-Arena zuerst weg (sonst bleibt sie samt Kamera-Steuerung stehen)
	lab = { arenaType = arenaType or "Land", ids = { a = id, b = compareId, target = "Iguanodon" }, boss = false, flag = 0 }
	rebuild()
	return lab
end
function AttackLab.play(clip: string, flags: number?)
	if lab then
		lab.flag = flags or 0
		local out = {}
		playAction(clip, function(text: string)
			table.insert(out, text)
		end)
		return out
	end
	return nil
end
function AttackLab.close()
	closeArena()
	lab = nil
	transport.loop = false
	transport.seek = nil
	transport.replay = nil
	local C = clock()
	if C then
		C.reset()
	end
end
function AttackLab.current(): any
	return lab
end

return AttackLab
