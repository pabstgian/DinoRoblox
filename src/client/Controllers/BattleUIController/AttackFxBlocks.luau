--!strict
--[[
	BattleUIController/AttackFxBlocks.luau – Effekt-Bausteine der Angriffe (Angriffsanimationen 11.12.2026,
	Politur 14.12.2026).

	Nachbau der VFX-Vorlagen (GIF-Vorschauen, docs/VFX.md) ohne Assets. Seit der Politur bauen alle Bausteine auf
	den gemeinsamen Teilen aus AttackFxKit.luau auf: weiche Glüh-Kugeln mit hellem Kern, spitz zulaufende Linien,
	runde Bögen, dünne flackernde Blitze, Funken mit Schwerkraft, weiche und scharfe Ringe. Jedes Teil blendet in
	wenigen Bildern ein, hat einen kurzen Höhepunkt und klingt weich aus; nichts wird gelöscht, solange es noch
	sichtbar ist. Die Zeit läuft über die Angriffs-Uhr (Zeitlupe/Pause im Labor).
	Jeder Baustein ist eine Funktion
	    Blocks.<name>(ctx, arg?)
	ctx (aus AttackFx.luau):
	    ctx.folder         Ordner der Arena (alles wird beim Ende/Abbruch mit ihm bzw. ctx.bin entfernt)
	    ctx.q              Qualität 0 (Handy/niedrig) .. 2 (hoch); ctx.n(k) = Anzahl × Qualitätsfaktor
	    ctx.s              Grössenfaktor (aus Modellgrösse, Rezept, Stufe, Krit/Block)
	    ctx.c1, ctx.c2     Farben          ctx.src()  Weltpunkt der Quelle (Maul, Schwanz, Fuss …, bewegt sich mit)
	    ctx.tgt()          Mitte des Ziels   ctx.ground()  Boden unter dem Ziel   ctx.home()  Boden unter dem Angreifer
	    ctx.dur            Dauer (Aufladen: bis zum Abflug; Strahl: bis zum Einschlag)
	    ctx.add(inst)      merkt ein Objekt (Abbruch räumt es weg)   ctx.alive()  false nach Abbruch
	    ctx.step(fn)       Funktion je Bild (dt, t) bis sie false zurückgibt oder abgebrochen wird
	    ctx.later(sec, fn) verzögert, entfällt nach Abbruch     ctx.screen  Bildschirm-Effekte erlaubt (nur Teilnehmer)
	Gruppen (AttackFx ordnet die Rezept-Namen danach): CHARGE (Aufladen), TRAVEL (Strahl/Geschoss),
	IMPACT (am Ziel), AFTER (Nachglühen), MINI (kleine Effekte des Normalangriffs).
	Vorlage je Baustein: Kommentar über der Funktion (welches GIF, welche Teile davon).
	Qualität 0 (Handy): weniger Partikel, kein Schein um Linien, kein Rauch, kein Licht – gewollt schlicht.
]]

local Players = game:GetService("Players")

local Kit = require(script.Parent:WaitForChild("AttackFxKit") :: ModuleScript) :: any

local Blocks = {}
Blocks.Kit = Kit

local V3 = Vector3.new
local CF = CFrame.new
local rand = math.random
local PI = math.pi
local TWO_PI = PI * 2

local TEX = Kit.TEX
Blocks.TEX = TEX

local WHITE = Color3.new(1, 1, 1)

local part = Kit.part
local tween = Kit.tween
local hoop = Kit.hoop
local growHoop = Kit.growHoop
local facing = Kit.facing
local anchorAt = Kit.anchor
local emitter = Kit.emitter
local puff = Kit.puff
local ns = Kit.ns
local cs = Kit.cs
local seq = Kit.seq
local randDir = Kit.randDir
local lightAt = Kit.light

Blocks.part = part
Blocks.tween = tween
Blocks.lightAt = lightAt
Blocks.lightning = Kit.lightning

-------------------------------------------------------------------------------- Helfer
local function flatDir(from: Vector3, to: Vector3): Vector3
	local d = to - from
	d = V3(d.X, 0, d.Z)
	if d.Magnitude < 1e-3 then
		return V3(1, 0, 0)
	end
	return d.Unit
end

--- Teil je Bild an einen Punkt setzen, solange es lebt (höchstens `seconds`).
local function follow(ctx: any, p: BasePart, point: () -> Vector3, seconds: number)
	ctx.step(function(_dt: number, t: number)
		if p.Parent == nil then
			return false
		end
		p.CFrame = CF(point())
		return t < seconds
	end)
end

--- Stachel: spitzes Dreieck (immer zur Kamera gedreht), unten breit, oben haarfein, mit hellem Grat in der Mitte.
--- Eis (Material Glass) leuchtet leicht und ist etwas durchsichtig, Fels nimmt das Licht der Arena an.
local function spike(ctx: any, base: Vector3, up: Vector3, height: number, width: number, color: Color3, material: Enum.Material?, life: number?): any
	local ice = material == Enum.Material.Glass
	local sh = Kit.streak(ctx, base, base, width * 1.3, color, { life = life or 2, glow = false })
	for _, e in sh.beams do
		e.beam.Transparency = ns(if ice then 0.2 else 0)
		e.beam.LightEmission = if ice then 0.6 else 0
		e.beam.LightInfluence = if ice then 0 else 0.7
	end
	sh.beams[2].beam.Color = cs(color:Lerp(WHITE, if ice then 0.7 else 0.3))
	return { shape = sh, base = base, tip = base + up.Unit * height }
end

--- Stachel aus dem Boden wachsen lassen (schiesst kurz über), nach `stay` Sekunden zieht er sich zurück und erlischt.
local function riseSpike(ctx: any, sp: any, _height: number, stay: number, _transparency: number?)
	local sh = sp.shape
	Kit.animate(sh.part, 0.13, function(e: number)
		Kit.setStreak(sh, sp.base:Lerp(sp.tip, e), nil)
	end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	ctx.later(stay, function()
		if sh.part.Parent ~= nil then
			Kit.animate(sh.part, 0.3, function(e: number)
				Kit.setStreak(sh, sp.tip:Lerp(sp.base, e), nil)
			end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Kit.streakOut(sh, 0.3)
		end
	end)
end

--- Geschoss-Kopf am Ziel: Leuchten weg, Schweif darf ausklingen.
local function finishHead(head: BasePart)
	for _, d in head:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d.Enabled = false
			d:Clear()
		end
	end
	Kit.life(head, 0.45)
end

--- Flug auf einer Bahn (Bezier), beschleunigt zum Ziel hin; ruft onHit am Ende.
local function fly(ctx: any, obj: BasePart, from: Vector3, ctrl: Vector3, toFn: () -> Vector3, seconds: number, onHit: ((Vector3) -> ())?)
	ctx.step(function(_dt: number, t: number)
		if obj.Parent == nil then
			return false
		end
		local u = math.clamp(t / seconds, 0, 1)
		local k = u ^ 1.6
		local to = toFn()
		local p = (1 - k) ^ 2 * from + 2 * (1 - k) * k * ctrl + k ^ 2 * to
		local ahead = (1 - k) * ctrl + k * to - p
		obj.CFrame = if ahead.Magnitude > 1e-3 then CFrame.lookAt(p, p + ahead) else CF(p)
		if u >= 1 then
			if onHit then
				onHit(to)
			end
			return false
		end
		return true
	end)
end

--- Weiche Flocken (Federn, Blätter): gestreckte Lichtpunkte, die trudeln und sinken.
local function flecks(ctx: any, pos: Vector3, count: number, c1: Color3, c2: Color3, size: number, speed: number, spin: number)
	puff(ctx, pos, count, {
		Texture = TEX.glow,
		Color = cs(c1, c2),
		Size = seq({ { 0, size * 0.4 }, { 0.15, size }, { 1, size * 0.5 } }),
		Transparency = seq({ { 0, 1 }, { 0.1, 0.05 }, { 0.7, 0.2 }, { 1, 1 } }),
		Squash = ns(1.4),
		Lifetime = NumberRange.new(0.8, 1.25),
		Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, -4, 0),
		Drag = 2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-spin, spin),
		LightEmission = 0.25,
	})
end

--- Rauch-/Nebelwolke, blendet weich ein und aus.
local function cloud(ctx: any, pos: Vector3, count: number, color: Color3, size0: number, size1: number, props: { [string]: any }?)
	local p: { [string]: any } = {
		Texture = TEX.smoke,
		Color = cs(color),
		Size = ns(size0, size1),
		Transparency = seq({ { 0, 1 }, { 0.15, 0.35 }, { 0.6, 0.6 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.8, 1.3),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-30, 30),
		Drag = 2.5,
		LightEmission = 0,
	}
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	puff(ctx, pos, count, p)
end

-------------------------------------------------------------------------------- Bildschirm (nur Teilnehmer)
local screenGui: ScreenGui? = nil
local function overlay(): ScreenGui?
	if screenGui ~= nil and screenGui.Parent ~= nil then
		return screenGui
	end
	local player = Players.LocalPlayer
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	if pg == nil then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AttackFxScreen"
	gui.ScreenInsets = Enum.ScreenInsets.None -- auch neben der Aussparung am Handy
	gui.ClipToDeviceSafeArea = false
	gui.ResetOnSpawn = false
	-- unter der Kampf-HUD (Band 30–39): Kombo-Kreise und HUD bleiben immer sichtbar
	gui.DisplayOrder = 29
	gui.Parent = pg
	screenGui = gui
	return gui
end

function Blocks.clearScreen()
	if screenGui ~= nil then
		screenGui:ClearAllChildren()
	end
end

-------------------------------------------------------------------------------- CHARGE (Aufladen)

-- lightning-charge-aura: Bodenring, Flammen-Kuppel um den Körper, kriechende Blitzbögen, aufsteigende Funken.
function Blocks.aura(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	local home = ctx.home()
	local r = ctx.reach * 0.9
	local ring, ringStrokes = hoop(ctx, CF(home + V3(0, 0.15, 0)), r * 2.2, ctx.c1, 0.06, 0.1, dur + 1)
	if ctx.q >= 1 then
		Kit.softRing(ctx, home + V3(0, 0.12, 0), r * 1.8, r * 2.8, ctx.c1, dur + 0.3, { tex = TEX.glow, alpha = 0.5 })
	end
	local holder = part(ctx, { Size = V3(r * 1.3, 0.4, r * 1.3), CFrame = CF(home + V3(0, ctx.height * 0.12, 0)), Transparency = 1, Life = dur + 1.3 })
	local flame = emitter(holder, {
		Texture = TEX.fire,
		Color = cs(ctx.c1:Lerp(WHITE, 0.55), ctx.c1),
		Size = seq({ { 0, 1.1 * s }, { 0.3, 2.1 * s }, { 1, 0.4 * s } }),
		Transparency = seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.7, 0.55 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.45, 0.8),
		Speed = NumberRange.new(ctx.height * 0.9, ctx.height * 1.4),
		SpreadAngle = Vector2.new(8, 8),
		Rotation = NumberRange.new(0, 360),
		Rate = ctx.n(28),
		EmissionDirection = Enum.NormalId.Top,
		Enabled = true,
	})
	local motes: ParticleEmitter? = nil
	if ctx.q >= 1 then
		motes = emitter(holder, {
			Color = cs(WHITE, ctx.c1),
			Size = seq({ { 0, 0.5 * s }, { 1, 0 } }),
			Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(ctx.height * 0.6, ctx.height * 1.1),
			SpreadAngle = Vector2.new(25, 25),
			Rate = ctx.n(22),
			EmissionDirection = Enum.NormalId.Top,
			Enabled = true,
		})
	end
	local nextArc = 0
	ctx.step(function(_dt: number, t: number)
		if ring.Parent == nil then
			return false
		end
		local pulse = 1 + 0.1 * math.sin(t * 12)
		ring.Size = V3(r * 2.2 * pulse, 0.05, r * 2.2 * pulse)
		if t >= nextArc and ctx.q >= 1 then
			nextArc = t + 0.11
			local base = home + V3((rand() - 0.5) * r * 1.4, rand() * ctx.height, (rand() - 0.5) * r * 1.4)
			Kit.lightning(ctx, base, base + randDir(0.6) * 2.4 * s, ctx.c2, 0.09 * s, 0.45 * s, 0.14, { branch = false })
		end
		return t < dur
	end)
	ctx.later(dur, function()
		flame.Enabled = false
		if motes then
			motes.Enabled = false
		end
		growHoop(ring, ringStrokes, 0.3, r * 3.2)
	end)
end

-- charge-shot: Lichtstreifen fliegen zur Quelle, eine Glüh-Kugel wächst dort (folgt dem Maul/der Pranke).
function Blocks.orb(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	Kit.glow(ctx, ctx.src(), 2.7 * s, ctx.c1, { life = dur + 0.12, hold = true, from = 0.12, to = 0.5, follow = ctx.src })
	local shell = Kit.inward(ctx, ctx.src(), 4 * s, ctx.c1, ctx.n(46), dur, { size = 0.36 * s })
	follow(ctx, shell, ctx.src, dur + 0.3)
end

-- awakening-burst (Anfang): Lichtstreifen werden von allen Seiten in einen Punkt gesaugt.
function Blocks.suck(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	local shell = Kit.inward(ctx, ctx.src(), 7 * s, ctx.c1:Lerp(WHITE, 0.4), ctx.n(60), dur, { size = 0.42 * s, life = 0.3 })
	follow(ctx, shell, ctx.src, dur + 0.3)
	if ctx.q >= 1 then
		Kit.glow(ctx, ctx.src(), 2 * s, ctx.c1:Lerp(WHITE, 0.5), { life = dur + 0.1, hold = true, from = 0.2, to = 0.3, alpha = 0.1, follow = ctx.src })
	end
	ctx.later(dur, function()
		Kit.flash(ctx, ctx.src(), 2.6 * s, ctx.c1, 0.12)
	end)
end

-- arcane-missiles (Abschuss-Siegel): zwei Ringe drehen sich vor der Quelle, kleine Sterne kreisen.
function Blocks.sigil(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	local r1, st1 = hoop(ctx, CF(ctx.src()), 2.2 * s, ctx.c1, 0.07, 0, dur + 1)
	local r2, st2 = hoop(ctx, CF(ctx.src()), 3.2 * s, ctx.c2, 0.05, 0.15, dur + 1)
	local gems = {}
	for _ = 1, ctx.n(4) do
		table.insert(gems, Kit.star(ctx, ctx.src(), 1.1 * s, ctx.c1, { life = dur + 0.2, white = false, spin = 160 }))
	end
	if ctx.q >= 1 then
		Kit.glow(ctx, ctx.src(), 2 * s, ctx.c2, { life = dur + 0.15, hold = true, alpha = 0.45, from = 0.3, to = 1.4, core = false, follow = function()
			return ctx.src() + ctx.dir * 1.2 * s
		end })
	end
	ctx.step(function(_dt: number, t: number)
		if r1.Parent == nil then
			return false
		end
		local p = ctx.src()
		local face = facing(p + ctx.dir * 1.2 * s, ctx.dir)
		r1.CFrame = face * CFrame.Angles(0.35 * math.sin(t * 5), t * 6, 0)
		r2.CFrame = face * CFrame.Angles(0, -t * 4, 0.35 * math.sin(t * 4))
		for i, g in gems do
			local a = t * 5 + i * TWO_PI / #gems
			g.CFrame = CFrame.lookAt(p, p + ctx.dir) * CF(math.cos(a) * 1.8 * s, math.sin(a) * 1.8 * s, -1.2 * s)
		end
		return t < dur
	end)
	ctx.later(dur, function()
		growHoop(r1, st1, 0.22, 3.2 * s)
		growHoop(r2, st2, 0.22, 4.4 * s)
	end)
end

-- hyperspace-jump: Sternstreifen schiessen radial vom Angreifer weg (Sprint, Sprung, Teleport).
function Blocks.warp(ctx: any)
	local s = ctx.s
	local function center(): Vector3
		return ctx.home() + V3(0, ctx.height * 0.5, 0)
	end
	local shell = Kit.outward(ctx, center(), math.max(ctx.reach * 0.6, 1.5 * s), ctx.c1, ctx.n(60), ctx.dur, { speed = 24 * s, size = 0.32 * s, life = 0.3 })
	follow(ctx, shell, center, ctx.dur + 0.3)
end

-- railgun (Aufladen): Lichtpunkt an der Quelle, aus dem immer schnellere Ringe pulsen.
function Blocks.rail(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	Kit.glow(ctx, ctx.src(), 1.3 * s, ctx.c1, { life = dur + 0.1, hold = true, from = 0.5, to = 0.4, follow = ctx.src })
	local nextRing = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextRing then
			local k = math.clamp(t / math.max(dur, 0.05), 0, 1)
			nextRing = t + 0.25 - 0.17 * k
			local ring, st = hoop(ctx, facing(ctx.src(), ctx.dir), 0.6 * s, ctx.c1, 0.1, 0.05, 0.6)
			growHoop(ring, st, 0.35, 3.5 * s)
		end
		return t < dur
	end)
end

-- Glut: Funken und Flammen steigen um den Angreifer auf (Feuer-Dinos, Segel).
function Blocks.embers(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	local holder = part(ctx, {
		Size = V3(ctx.reach, ctx.height * 0.6, ctx.reach),
		CFrame = CF(ctx.home() + V3(0, ctx.height * 0.35, 0)),
		Transparency = 1,
		Life = dur + 1.4,
	})
	-- Box-Form: der Emitter hängt direkt am Teil (dessen Grösse bestimmt die Fläche)
	local fire = emitter(holder, {
		Texture = TEX.fire,
		Color = cs(ctx.c1:Lerp(WHITE, 0.4), ctx.c2),
		Size = seq({ { 0, 0.6 * s }, { 0.25, 1.5 * s }, { 1, 0 } }),
		Transparency = seq({ { 0, 1 }, { 0.15, 0.2 }, { 0.7, 0.5 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(2 * s, 5 * s),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = V3(0, 8 * s, 0),
		Rotation = NumberRange.new(0, 360),
		Rate = ctx.n(40),
		EmissionDirection = Enum.NormalId.Top,
		Enabled = true,
	})
	local glints = emitter(holder, {
		Color = cs(WHITE, ctx.c1),
		Size = seq({ { 0, 0.4 * s }, { 1, 0 } }),
		Squash = ns(1.8),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(4 * s, 9 * s),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = V3(0, 6 * s, 0),
		Rate = ctx.n(18),
		EmissionDirection = Enum.NormalId.Top,
		Enabled = true,
	})
	ctx.later(dur, function()
		fire.Enabled = false
		glints.Enabled = false
	end)
	lightAt(ctx, ctx.home() + V3(0, ctx.height * 0.5, 0), ctx.c1, 18 * s, dur + 0.2, 2)
end

-- frost-nova (Anfang): Frostnebel am Boden, Eiskristalle wachsen um den Angreifer.
function Blocks.frost(ctx: any)
	local s = ctx.s
	local dur = ctx.dur
	local home = ctx.home()
	local count = ctx.n(8)
	for i = 1, count do
		local a = i * TWO_PI / count
		local base = home + V3(math.cos(a), 0, math.sin(a)) * ctx.reach * 0.9
		local at = (i / count) * dur * 0.7
		ctx.later(at, function()
			local h = (1.2 + rand()) * s
			local list = spike(ctx, base, V3(math.cos(a) * 0.3, 1, math.sin(a) * 0.3), h, 0.5 * s, ctx.c1, Enum.Material.Glass, dur + 1.2)
			riseSpike(ctx, list, h, math.max(dur - at, 0.1), 0.25)
			if ctx.q >= 1 and i % 3 == 0 then
				Kit.star(ctx, base + V3(0, h, 0), 1.2 * s, ctx.c2, { life = 0.35, spin = 90 })
			end
		end)
	end
	Kit.softRing(ctx, home + V3(0, 0.12, 0), ctx.reach, ctx.reach * 2.6, ctx.c2, dur + 0.2, { alpha = 0.4 })
	if ctx.q >= 1 then
		cloud(ctx, home + V3(0, 0.5, 0), 22, ctx.c2, 2.5 * s, 4 * s, {
			Speed = NumberRange.new(2 * s, 4 * s),
			SpreadAngle = Vector2.new(180, 10),
			LightEmission = 0.3,
		})
	end
end

-- Gewitter: Blitze schlagen von oben in den Angreifer (lädt ihn auf).
function Blocks.storm(ctx: any)
	local s = ctx.s
	local nextBolt = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextBolt then
			nextBolt = t + 0.22
			local top = ctx.home() + V3((rand() - 0.5) * 6 * s, ctx.height + 14 * s, (rand() - 0.5) * 6 * s)
			local hit = ctx.home() + V3(0, ctx.height * 0.7, 0)
			Kit.lightning(ctx, top, hit, ctx.c1, 0.16 * s, 1.3 * s, 0.16)
			Kit.flash(ctx, hit, 2.4 * s, ctx.c1, 0.14)
			lightAt(ctx, hit, ctx.c1, 20, 0.18, 3)
		end
		return t < ctx.dur
	end)
end

-- Brüll-Wellen: Schallringe laufen vom Maul nach vorn und werden dabei grösser.
function Blocks.roarWave(ctx: any)
	local s = ctx.s
	local nextRing = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextRing then
			nextRing = t + 0.14
			local p = ctx.src()
			local cf = facing(p, ctx.dir)
			local ring, st = hoop(ctx, cf, 1.2 * s, ctx.c1, 0.1, 0.15, 0.8)
			growHoop(ring, st, 0.5, 6 * s, cf + ctx.dir * 5 * s)
			if ctx.q >= 2 then
				local inner, ist = hoop(ctx, cf, 0.7 * s, WHITE, 0.06, 0.3, 0.8)
				growHoop(inner, ist, 0.4, 3.6 * s, cf + ctx.dir * 4 * s)
			end
		end
		return t < ctx.dur
	end)
end

-------------------------------------------------------------------------------- TRAVEL (Strahl, Geschoss)

-- energy-beam, red-laser-beam, void-beam, water-stream-beam, railgun (Schuss): Strahl Quelle -> Ziel.
-- Der Strahl schiesst zum Ziel, schwillt beim Abfeuern kurz an, spritzt am Ziel auseinander, fällt am Ende zur
-- Linie zusammen und erlischt. style: "energy" (weisser Kern, weicher Farbsaum), "laser" (schmal, hell),
-- "void" (dunkler Kern + Doppelspirale), "water" (Wasserkern + Blasen), "rail" (Kopf vorne, danach Perlenrest).
function Blocks.beam(ctx: any, style: string?)
	local s = ctx.s
	local kind = style or "energy"
	local hold = 0.42 + (if ctx.tier >= 4 then 0.25 else 0)
	local out = 0.22
	local srcP, a0 = anchorAt(ctx, ctx.src(), hold + out + 0.8)
	local dstP, a1 = anchorAt(ctx, ctx.src(), hold + out + 0.8)
	local beams = {}
	local function mk(width: number, color: Color3, alpha: number, curve: number?, light: number?): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0 = 0
		b.Width1 = 0
		b.Color = cs(color)
		b.LightEmission = light or 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = if curve then 20 else 1
		b.Transparency = ns(alpha)
		b.CurveSize0 = curve or 0
		b.CurveSize1 = -(curve or 0)
		b.Parent = srcP
		table.insert(beams, { beam = b, width = width, curve = curve })
		return b
	end
	local w = 1.4 * s
	if kind == "laser" then
		mk(w * 0.22, WHITE, 0)
		mk(w * 0.6, ctx.c1, 0.15)
		mk(w * 1.3, ctx.c1, 0.72)
	elseif kind == "void" then
		mk(w * 1.2, ctx.c1, 0.2, nil, 0.3)
		mk(w * 2, ctx.c1, 0.75)
		mk(w * 0.25, WHITE, 0, 3 * s)
		mk(w * 0.25, ctx.c2, 0, -3 * s)
	elseif kind == "water" then
		mk(w * 1.0, ctx.c1, 0.25, nil, 0.6)
		mk(w * 1.7, ctx.c2, 0.72, nil, 0.6)
		mk(w * 0.3, WHITE, 0.1, 0.6 * s)
		mk(w * 0.3, WHITE, 0.1, -0.6 * s)
	elseif kind == "rail" then
		mk(w * 0.4, WHITE, 0)
		mk(w * 0.9, ctx.c1, 0.15)
		mk(w * 1.6, ctx.c1, 0.72)
	else
		mk(w * 0.42, WHITE, 0)
		mk(w * 1.0, ctx.c1, 0.15)
		mk(w * 1.7, ctx.c1, 0.6)
		if ctx.q >= 1 then
			mk(w * 2.5, ctx.c2, 0.82)
		end
	end
	-- Mündung und Auftreffpunkt glühen, solange der Strahl steht
	Kit.glow(ctx, ctx.src(), w * 2.2, ctx.c1, { life = hold + out, hold = true, from = 0.4, to = 0.3, follow = ctx.src })
	local reachIn = math.max(ctx.dur * 0.85, 0.05)
	local hitGlow: BasePart? = nil
	local spray: ParticleEmitter? = nil
	local edge: ParticleEmitter? = nil
	local edgeHolder: BasePart? = nil
	if ctx.q >= 1 and kind ~= "laser" then
		edgeHolder = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(ctx.src()), Transparency = 1, Life = hold + out + 0.8 })
		edge = emitter(edgeHolder :: BasePart, {
			Texture = if kind == "water" then TEX.ring else TEX.glow,
			Color = cs(ctx.c1, WHITE),
			Size = seq({ { 0, 0 }, { 0.3, 0.5 * s }, { 1, 0 } }),
			Lifetime = NumberRange.new(0.25, 0.5),
			Speed = NumberRange.new(2 * s, 5 * s),
			SpreadAngle = Vector2.new(180, 180),
			Rate = ctx.n(60),
			LightEmission = if kind == "water" then 0.5 else 1,
			Enabled = true,
		})
	end
	ctx.step(function(_dt: number, t: number)
		if srcP.Parent == nil then
			return false
		end
		local a = ctx.src()
		local b = ctx.tgt()
		local reach = math.clamp(t / reachIn, 0, 1) ^ 1.5
		local tip = a:Lerp(b, reach)
		srcP.CFrame = CF(a)
		dstP.CFrame = CF(tip)
		-- Anschwellen beim Abfeuern, leichtes Pulsieren, am Ende zur Linie zusammenfallen
		local f = if t < 0.1 then 1.35 * (t / 0.1) else 1 + 0.35 * math.exp(-(t - 0.1) * 10)
		f *= 1 + 0.08 * math.sin(t * 38)
		if t > hold then
			local e = math.clamp((t - hold) / out, 0, 1)
			f *= (1 - e) ^ 2
		end
		for i, e in beams do
			local width = e.width * f
			e.beam.Width0 = width
			e.beam.Width1 = width * 0.85
			if kind == "void" and e.curve then
				local c = 3 * s * math.sin(t * 18 + i * PI)
				e.beam.CurveSize0 = c
				e.beam.CurveSize1 = -c
			end
		end
		if reach >= 1 and hitGlow == nil and t < hold then
			-- am Ziel spritzt der Strahl auseinander
			hitGlow = Kit.glow(ctx, b, w * 2.6, ctx.c1, { life = math.max(hold - t, 0.1) + out, hold = true, from = 0.5, to = 0.3, follow = ctx.tgt })
			local sprayHolder = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CFrame.lookAt(b, a), Transparency = 1, Life = hold - t + 1 })
			spray = emitter(sprayHolder, {
				Color = cs(WHITE, ctx.c1),
				Size = seq({ { 0, 0.45 * s }, { 1, 0 } }),
				Squash = ns(2.2),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Lifetime = NumberRange.new(0.2, 0.4),
				Speed = NumberRange.new(9 * s, 17 * s),
				SpreadAngle = Vector2.new(70, 70),
				Acceleration = V3(0, -20 * s, 0),
				Rate = ctx.n(70),
				EmissionDirection = Enum.NormalId.Front,
				Enabled = true,
			})
		end
		if edgeHolder then
			local d = tip - a
			if d.Magnitude > 0.1 then
				edgeHolder.Size = V3(w, w, d.Magnitude)
				edgeHolder.CFrame = CFrame.lookAt((a + tip) * 0.5, tip + d.Unit * 0.01)
			end
		end
		return t < hold + out
	end)
	ctx.later(hold, function()
		if edge then
			edge.Enabled = false
		end
		if spray then
			spray.Enabled = false
		end
		if kind == "rail" and ctx.q >= 1 then
			-- Perlenrest wie im railgun-GIF: eine Kette weicher Lichtpunkte, die verblasst
			local rest = Kit.streak(ctx, ctx.src(), ctx.tgt(), w * 0.7, ctx.c1, { life = 0.6, tail = 1, core = false, glow = false })
			local b = rest.beams[1].beam
			b.Texture = TEX.glow
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = w * 0.9
			b.Transparency = ns(0)
			Kit.streakOut(rest, 0.5)
		end
	end)
	lightAt(ctx, ctx.src(), ctx.c1, 20 * s, hold, 3)
end

-- fireball: Glüh-Kugel mit spitz auslaufendem Schweif fliegt im Bogen auf das Ziel und beschleunigt dabei.
function Blocks.comet(ctx: any)
	local s = ctx.s
	local from = ctx.src()
	local d = 1.6 * s
	local head = Kit.glow(ctx, from, d * 1.9, ctx.c1, { life = ctx.dur + 0.1, hold = true, from = 0.6, to = 1 })
	Kit.trail(head, ctx.c1, d * 0.9, 0.32, ctx.c2)
	if ctx.q >= 1 then
		emitter(head, {
			Texture = TEX.fire,
			Color = cs(ctx.c1, ctx.c2),
			Size = seq({ { 0, d }, { 1, 0 } }),
			Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.2, 0.35),
			Speed = NumberRange.new(0.5, 1),
			Rotation = NumberRange.new(0, 360),
			Rate = ctx.n(60),
			Enabled = true,
		})
	end
	local mid = (from + ctx.tgt()) * 0.5 + V3(0, 6 * s, 0)
	fly(ctx, head, from, mid, ctx.tgt, ctx.dur, function()
		finishHead(head)
	end)
end

-- arcane-missiles: mehrere Lenkgeschosse mit leuchtendem Kopf und spitzem Schweif auf gebogenen Bahnen,
-- versetzt gestartet; jedes blitzt beim Aufprall kurz auf.
function Blocks.missiles(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 3), 2, 7)
	n = math.max(2, ctx.n(n))
	local flight = math.max(ctx.dur - 0.06 * (n - 1), 0.15)
	for i = 1, n do
		ctx.later((i - 1) * 0.06, function()
			local from = ctx.src()
			local side = flatDir(from, ctx.tgt()):Cross(Vector3.yAxis)
			local bend = side * ((i % 2) * 2 - 1) * (3 + rand() * 3) * s + V3(0, (2 + rand() * 3) * s, 0)
			local color = if i % 2 == 0 then ctx.c2 else ctx.c1
			local time = math.max(flight - (i - 1) * 0.03, 0.12)
			local head = Kit.glow(ctx, from, 1.3 * s, color, { life = time + 0.1, hold = true, from = 0.7, to = 1 })
			Kit.trail(head, color, 0.7 * s, 0.28)
			fly(ctx, head, from, (from + ctx.tgt()) * 0.5 + bend, ctx.tgt, time, function(at: Vector3)
				finishHead(head)
				Kit.flash(ctx, at + randDir() * 0.5 * s, 2 * s, color, 0.14)
			end)
		end)
	end
end

-- charge-shot (Schuss): länglicher Lichtbolzen mit Ringen fliegt gerade.
function Blocks.bolt(ctx: any)
	local s = ctx.s
	local from = ctx.src()
	local head = Kit.glow(ctx, from, 2.4 * s, ctx.c1, { life = ctx.dur + 0.1, hold = true, from = 0.7, to = 1 })
	Kit.trail(head, ctx.c1, 1.5 * s, 0.22)
	local rings = {}
	for _ = 1, ctx.n(3) do
		local hp, hs = hoop(ctx, CF(from), 2.4 * s, ctx.c1, 0.08, 0.1, ctx.dur + 1)
		table.insert(rings, { part = hp, strokes = hs })
	end
	ctx.step(function(_dt: number, t: number)
		if head.Parent == nil then
			return false
		end
		local k = math.clamp(t / ctx.dur, 0, 1) ^ 1.4
		local a, b = ctx.src(), ctx.tgt()
		local p = a:Lerp(b, k)
		local look = CFrame.lookAt(p, b + (b - a).Unit * 0.01)
		head.CFrame = look
		for i, r in rings do
			r.part.CFrame = look * CF(0, 0, i * 1.2 * s) * CFrame.Angles(-PI * 0.5, 0, 0)
		end
		if k >= 1 then
			finishHead(head)
			for _, r in rings do
				growHoop(r.part, r.strokes, 0.14, 3.6 * s)
			end
			return false
		end
		return true
	end)
end

-- wind-blade-volley: runde Sichelklingen fliegen nacheinander, Blätter wirbeln mit.
function Blocks.blades(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 3), 1, 6)
	n = math.max(1, ctx.n(n))
	local flight = math.max(ctx.dur - 0.07 * (n - 1), 0.15)
	for i = 1, n do
		ctx.later((i - 1) * 0.07, function()
			local from = ctx.src() + V3(0, (i - (n + 1) * 0.5) * 0.6 * s, 0)
			local blade = Kit.arc(ctx, CF(from), 1.6 * s, -PI * 0.45, PI * 0.45, 0.55 * s, ctx.c1, { mode = "moon", life = flight + 0.5 })
			local tilt = ((i % 2) * 2 - 1) * (0.35 + rand() * 0.4)
			Kit.setWidth(blade, 0)
			ctx.step(function(_dt: number, t: number)
				if blade.part.Parent == nil then
					return false
				end
				local k = math.clamp(t / flight, 0, 1)
				Kit.setWidth(blade, math.min(t / 0.05, 1))
				local target = ctx.tgt()
				local p = from:Lerp(target, k ^ 1.3)
				-- Bauch der Sichel nach vorn, um die Flugachse geneigt und langsam rollend
				blade.part.CFrame = CFrame.lookAt(p, target + (target - from).Unit * 0.01) * CFrame.Angles(0, PI * 0.5, 0) * CFrame.Angles(tilt + t * 2.5, 0, 0)
				if k >= 1 then
					Kit.streakOut(blade, 0.1)
					return false
				end
				return true
			end)
		end)
	end
	if ctx.q >= 1 then
		flecks(ctx, ctx.src(), 12, ctx.c2, ctx.c1, 0.45 * s, 12 * s, 260)
	end
end

-- sniper-tracer: Mündungsblitz an der Quelle, dünne spitze Leuchtspur, die sofort zusammenfällt.
function Blocks.tracer(ctx: any)
	local s = ctx.s
	ctx.later(math.max(ctx.dur - 0.06, 0), function()
		local a, b = ctx.src(), ctx.tgt()
		Kit.flash(ctx, a, 2.2 * s, ctx.c1, 0.14)
		Kit.star(ctx, a, 2.6 * s, ctx.c1, { life = 0.18 })
		local line = Kit.streak(ctx, a, b, 0.5 * s, ctx.c1, { life = 0.5, tail = 0.12 })
		Kit.streakOut(line, 0.24)
	end)
end

-- earth-spikes: glühende Linie am Boden, Stacheln brechen nacheinander bis zum Ziel hervor.
function Blocks.spikes(ctx: any)
	local s = ctx.s
	local a, b = ctx.home(), ctx.ground()
	local dir = flatDir(a, b)
	local dist = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
	local count = math.clamp(math.floor(dist / (2.2 * s)), 3, ctx.n(12))
	local lift = V3(0, 0.15, 0)
	local line = Kit.streak(ctx, a + lift, a + lift, 0.8 * s, ctx.c2, { life = ctx.dur + 1.4, tail = 0.5, core = ctx.q >= 1 })
	Kit.animate(line.part, ctx.dur, function(e: number)
		Kit.setStreak(line, nil, (a + lift):Lerp(b + lift, e))
	end)
	ctx.later(ctx.dur + 0.3, function()
		Kit.streakOut(line, 0.5)
	end)
	for i = 1, count do
		local k = i / count
		ctx.later(ctx.dur * k * 0.95, function()
			local base = a + dir * dist * k + dir:Cross(Vector3.yAxis) * (rand() - 0.5) * 1.2 * s
			local h = (1.5 + 2.5 * k + rand()) * s
			local list = spike(ctx, base, V3((rand() - 0.5) * 0.3, 1, (rand() - 0.5) * 0.3), h, 0.9 * s, ctx.c1, Enum.Material.Slate, 2.6)
			riseSpike(ctx, list, h, 0.7 + 0.3 * k)
			if ctx.q >= 1 then
				cloud(ctx, base, 5, ctx.c1:Lerp(Color3.fromRGB(120, 105, 90), 0.6), 0.8 * s, 1.7 * s, {
					Lifetime = NumberRange.new(0.4, 0.7),
					Speed = NumberRange.new(3 * s, 6 * s),
					SpreadAngle = Vector2.new(50, 50),
				})
			end
		end)
	end
end

-- earthsplitter-cleave: glühender, zackiger Riss im Boden läuft zum Ziel, Brocken springen im Bogen hoch.
function Blocks.crack(ctx: any)
	local s = ctx.s
	local a, b = ctx.home(), ctx.ground()
	local dir = flatDir(a, b)
	local side = dir:Cross(Vector3.yAxis)
	local dist = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
	local n = math.clamp(math.floor(dist / (1.8 * s)), 4, if ctx.q >= 2 then 14 elseif ctx.q >= 1 then 8 else 5)
	local prev = a + V3(0, 0.14, 0)
	for i = 1, n do
		local k = i / n
		ctx.later(ctx.dur * k * 0.9, function()
			local p = a + dir * dist * k + side * (rand() - 0.5) * 1.4 * s + V3(0, 0.14, 0)
			local last = i == n
			local seg = Kit.streak(ctx, prev, p, 0.55 * s, ctx.c1, { life = 2.2, tail = if last then 0.2 else 1 })
			for _, e in seg.beams do
				e.beam.Transparency = ns(e.alpha.Keypoints[#e.alpha.Keypoints].Value)
			end
			Kit.setWidth(seg, 0)
			Kit.animate(seg.part, 0.06, function(e: number)
				Kit.setWidth(seg, e)
			end)
			ctx.later(1.1, function()
				Kit.streakOut(seg, 0.6)
			end)
			prev = p
			if ctx.q >= 1 and i % 2 == 0 then
				local rock = part(ctx, { Shape = Enum.PartType.Ball, Size = V3(0.7, 0.7, 0.7) * s, CFrame = CF(p), Color = Color3.fromRGB(90, 75, 65), Material = Enum.Material.Slate, Life = 1.2 })
				Kit.toss(rock, V3(0, 14 * s, 0) + side * (rand() - 0.5) * 8 * s, 0.6, 46 * s)
				Kit.sparks(ctx, p, 4, ctx.c1, { speed = 8 * s, size = 0.35 * s, spread = 50, dir = Vector3.yAxis, gravity = 30 * s })
			end
		end)
	end
end

-- Wasserwelle: eine runde Wasserwalze mit Schaumkrone rollt am Boden zum Ziel und bäumt sich auf.
function Blocks.wave(ctx: any)
	local s = ctx.s
	local a = ctx.home()
	local dir = flatDir(a, ctx.ground())
	local start = CFrame.lookAt(a + V3(0, 1.2 * s, 0), a + V3(0, 1.2 * s, 0) + dir)
	local wall = part(ctx, {
		Shape = Enum.PartType.Cylinder,
		Size = V3(6 * s, 3 * s, 3 * s),
		CFrame = start,
		Color = ctx.c1,
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		FadeIn = 0.08,
		Life = ctx.dur + 1,
	})
	local crest = part(ctx, { Size = V3(5.6 * s, 0.3, 0.6 * s), CFrame = start * CF(0, 1.5 * s, 0), Transparency = 1, Life = ctx.dur + 1.2 })
	local foam = emitter(crest, {
		Color = cs(WHITE, ctx.c1),
		Size = seq({ { 0, 0.5 * s }, { 0.4, 0.9 * s }, { 1, 0 } }),
		Transparency = seq({ { 0, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(3 * s, 7 * s),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = V3(0, -18 * s, 0),
		Rate = ctx.n(70),
		LightEmission = 0.6,
		EmissionDirection = Enum.NormalId.Top,
		Enabled = true,
	})
	ctx.step(function(_dt: number, t: number)
		if wall.Parent == nil then
			return false
		end
		local k = math.clamp(t / ctx.dur, 0, 1)
		local d = (3 + 2 * math.sin(k * PI)) * s
		local p = a:Lerp(ctx.ground(), k) + V3(0, d * 0.4, 0)
		local cf = CFrame.lookAt(p, p + dir)
		wall.CFrame = cf
		wall.Size = V3(6 * s, d, d)
		crest.CFrame = cf * CF(0, d * 0.5, 0)
		if k >= 1 then
			foam.Enabled = false
			Kit.fade({ wall }, 0.14)
			return false
		end
		return true
	end)
end

-- Meteor: brennender Fels fällt vom Himmel auf das Ziel und wird dabei schneller.
function Blocks.meteor(ctx: any)
	local s = ctx.s
	local target = ctx.ground()
	local from = target + V3(18 * s, 45 * s, -10 * s)
	local rock = part(ctx, {
		Shape = Enum.PartType.Ball,
		Size = V3(3, 3, 3) * s,
		CFrame = CF(from),
		Color = Color3.fromRGB(70, 45, 35),
		Material = Enum.Material.Slate,
		Life = ctx.dur + 0.6,
	})
	Kit.trail(rock, ctx.c1, 3 * s, 0.5, ctx.c2)
	Kit.glow(ctx, from, 6 * s, ctx.c1, { life = ctx.dur + 0.05, hold = true, from = 0.7, to = 1.2, alpha = 0.1, follow = function()
		return rock.Position
	end })
	if ctx.q >= 1 then
		emitter(rock, {
			Texture = TEX.fire,
			Color = cs(ctx.c1, ctx.c2),
			Size = seq({ { 0, 4.5 * s }, { 1, 0 } }),
			Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.3, 0.5),
			Speed = NumberRange.new(1, 3),
			Rotation = NumberRange.new(0, 360),
			Rate = ctx.n(50),
			Enabled = true,
		})
	end
	fly(ctx, rock, from, (from + target) * 0.5 + V3(0, 6 * s, 0), ctx.ground, ctx.dur, function()
		rock.Transparency = 1
		finishHead(rock)
	end)
end

-- Blitzkette: dünne, helle Blitze springen von der Quelle zum Ziel (dreimal flackernd).
function Blocks.chain(ctx: any)
	local s = ctx.s
	for i = 0, 2 do
		ctx.later(math.max(ctx.dur - 0.18 + i * 0.07, 0), function()
			Kit.lightning(ctx, ctx.src(), ctx.tgt(), if i == 1 then WHITE else ctx.c1, 0.16 * s, 1.1 * s, 0.15)
			if i == 0 then
				Kit.flash(ctx, ctx.tgt(), 2.6 * s, ctx.c1, 0.16)
			end
		end)
	end
	ctx.later(math.max(ctx.dur - 0.18, 0), function()
		lightAt(ctx, ctx.tgt(), ctx.c1, 25 * s, 0.3, 5)
	end)
end

-- Atem: Kegel aus Feuer, Frost oder Gift strömt aus dem Maul auf das Ziel, heller Kern in der Mitte.
function Blocks.breath(ctx: any, kind: string?)
	local s = ctx.s
	local holder = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(ctx.src()), Transparency = 1, Life = ctx.dur + 1.5 })
	local tex = if kind == "frost" or kind == "poison" then TEX.smoke else TEX.fire
	local e = emitter(holder, {
		Texture = tex,
		Color = cs(ctx.c1, ctx.c2),
		Size = ns(1.2 * s, 4 * s),
		Transparency = seq({ { 0, 0.6 }, { 0.15, 0.15 }, { 0.7, 0.5 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.35, 0.5),
		Speed = NumberRange.new(28 * s, 36 * s),
		SpreadAngle = Vector2.new(12, 12),
		Rotation = NumberRange.new(0, 360),
		Rate = ctx.n(120),
		LightEmission = if kind == "poison" then 0.5 else 1,
		EmissionDirection = Enum.NormalId.Front,
	})
	local core: ParticleEmitter? = nil
	if ctx.q >= 1 then
		core = emitter(holder, {
			Color = cs(WHITE, ctx.c1),
			Size = seq({ { 0, 0.7 * s }, { 1, 1.6 * s } }),
			Transparency = seq({ { 0, 0.2 }, { 0.6, 0.5 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.25, 0.35),
			Speed = NumberRange.new(30 * s, 38 * s),
			SpreadAngle = Vector2.new(5, 5),
			Rate = ctx.n(60),
			EmissionDirection = Enum.NormalId.Front,
		})
	end
	local start = math.max(ctx.dur - 0.45, 0)
	Kit.glow(ctx, ctx.src(), 2.2 * s, ctx.c1, { life = ctx.dur + 0.3, hold = true, from = 0.2, to = 0.4, alpha = 0.2, follow = ctx.src })
	ctx.step(function(_dt: number, t: number)
		if holder.Parent == nil then
			return false
		end
		holder.CFrame = CFrame.lookAt(ctx.src(), ctx.tgt())
		local on = t >= start and t < ctx.dur + 0.25
		e.Enabled = on
		if core then
			core.Enabled = on
		end
		return t < ctx.dur + 0.3
	end)
	lightAt(ctx, ctx.src(), ctx.c1, 18 * s, ctx.dur + 0.3, 2)
end

-- Bodenwellen: Ringe laufen über den Boden vom Angreifer zum Ziel (Stampfen, Beben).
function Blocks.quake(ctx: any)
	local s = ctx.s
	local a, b = ctx.home(), ctx.ground()
	for i = 0, 3 do
		ctx.later(math.max(ctx.dur - 0.45, 0) + i * 0.09, function()
			local p = a:Lerp(b, (i + 1) / 4) + V3(0, 0.15, 0)
			local ring, st = hoop(ctx, CF(p), 1.5 * s, ctx.c1, 0.12, 0.1, 0.8)
			growHoop(ring, st, 0.4, 7 * s)
			if ctx.q >= 1 then
				Kit.softRing(ctx, p, 1.5 * s, 8 * s, ctx.c1, 0.45, { alpha = 0.5 })
				cloud(ctx, p + V3(0, 0.3, 0), 3, Color3.fromRGB(150, 130, 110), 0.9 * s, 1.8 * s, {
					Lifetime = NumberRange.new(0.4, 0.6),
					Speed = NumberRange.new(2 * s, 4 * s),
					SpreadAngle = Vector2.new(80, 15),
				})
			end
		end)
	end
end

-- Doppelspirale (Hybride): zwei Glüh-Kugeln in beiden Farben winden sich mit Schweif zum Ziel.
function Blocks.spiral(ctx: any)
	local s = ctx.s
	local heads = {
		Kit.glow(ctx, ctx.src(), 1.7 * s, ctx.c1, { life = ctx.dur + 0.1, hold = true, from = 0.7, to = 1 }),
		Kit.glow(ctx, ctx.src(), 1.7 * s, ctx.c2, { life = ctx.dur + 0.1, hold = true, from = 0.7, to = 1 }),
	}
	Kit.trail(heads[1], ctx.c1, 0.9 * s, 0.4)
	Kit.trail(heads[2], ctx.c2, 0.9 * s, 0.4)
	ctx.step(function(_dt: number, t: number)
		if heads[1].Parent == nil then
			return false
		end
		local k = math.clamp(t / ctx.dur, 0, 1) ^ 1.3
		local a, b = ctx.src(), ctx.tgt()
		local look = CFrame.lookAt(a:Lerp(b, k), b + (b - a).Unit * 0.01)
		local r = 2 * s * (1 - k * 0.8)
		for i, h in heads do
			local ang = t * 16 + i * PI
			h.CFrame = look * CF(math.cos(ang) * r, math.sin(ang) * r, 0)
		end
		if k >= 1 then
			for _, h in heads do
				finishHead(h)
			end
			return false
		end
		return true
	end)
end

-------------------------------------------------------------------------------- IMPACT (am Ziel)

-- anime-impact-frame: ein Bild lang dunkler Rahmen mit weissen Speedlines (nur Teilnehmer), dann Stern.
function Blocks.frame(ctx: any)
	if ctx.screen then
		local gui = overlay()
		if gui ~= nil then
			local root = Instance.new("Frame")
			root.Size = UDim2.fromScale(1, 1)
			root.BackgroundColor3 = Color3.new(0, 0, 0)
			root.BackgroundTransparency = 0.45
			root.BorderSizePixel = 0
			root.Parent = gui
			local lines = if ctx.q >= 1 then 36 else 18
			-- 19.12.2026: Strahlen um das Ziel auf dem Bildschirm (Roblox dreht um die Mitte des Rahmens, nicht um den
			-- AnchorPoint; vorher lag der Strahlenkranz dadurch weit rechts neben dem Ziel)
			local cam = workspace.CurrentCamera
			local view = cam.ViewportSize
			local sp, seen = cam:WorldToViewportPoint(ctx.tgt())
			-- der Bildpunkt gilt ohne Aussparung, die ScreenGui geht über den ganzen Bildschirm
			local insets = game:GetService("GuiService")
			local whole = insets:GetInsetArea(Enum.ScreenInsets.None)
			local shift = insets:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets).Min - whole.Min
			local mid = if seen and whole.Width > 0 and whole.Height > 0
				then Vector2.new(math.clamp((sp.X + shift.X) / whole.Width, 0.15, 0.85), math.clamp((sp.Y + shift.Y) / whole.Height, 0.15, 0.85))
				else Vector2.new(0.5, 0.5)
			local long = math.max(view.X, view.Y) * 0.7
			for i = 1, lines do
				local rot = i * 360 / lines + rand(-4, 4)
				local f = Instance.new("Frame")
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Position = UDim2.new(mid.X, math.cos(math.rad(rot)) * long * 0.5, mid.Y, math.sin(math.rad(rot)) * long * 0.5)
				f.Size = UDim2.fromOffset(long, 2 + rand(0, 3))
				f.Rotation = rot
				f.BackgroundColor3 = WHITE
				f.BackgroundTransparency = 0.1
				f.BorderSizePixel = 0
				local inner = Instance.new("UIGradient")
				inner.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.35, 1),
					NumberSequenceKeypoint.new(0.4, 0),
					NumberSequenceKeypoint.new(1, 0.6),
				})
				inner.Parent = f
				f.Parent = root
			end
			-- weich weg statt harter Schnitt
			Kit.life(root, 0.14)
			ctx.later(0.07, function()
				tween(root, 0.06, { BackgroundTransparency = 1 })
			end)
		end
	end
	Blocks.star(ctx)
end

-- anime-impact-frame (Stern) / awakening-burst (gross): stachliger Leuchtstern am Ziel, springt kurz über.
function Blocks.star(ctx: any, big: string?)
	local s = ctx.s * (if big == "big" then 2.2 else 1)
	local c = ctx.tgt()
	Kit.star(ctx, c, 7 * s, ctx.c1, { life = 0.42 })
	if ctx.q >= 1 then
		-- Stacheln: am Stern dick, nach aussen haarfein
		local rays = ctx.n(if big == "big" then 12 else 8)
		for i = 1, rays do
			local d = randDir()
			local len = (if i % 2 == 0 then 4.2 else 2.8) * s
			local ray = Kit.streak(ctx, c + d * 0.4 * s, c, 0.5 * s, if i % 3 == 0 then WHITE else ctx.c1, { life = 0.4, glow = false, core = false })
			Kit.animate(ray.part, 0.1, function(e: number)
				Kit.setStreak(ray, c + d * (0.4 * s + len * e), nil)
			end, Enum.EasingStyle.Back, Enum.EasingDirection.Out, function()
				Kit.streakOut(ray, 0.2)
			end)
		end
	end
end

-- Schockring am Boden (und senkrecht): scharfer Ring mit weichem Schein, bremst beim Wachsen aus.
function Blocks.ring(ctx: any, big: string?)
	local s = ctx.s * (if big == "big" then 3 else 1)
	local p = ctx.ground() + V3(0, 0.2, 0)
	local ring, st = hoop(ctx, CF(p), 2 * s, ctx.c1, 0.1, 0, 1.2)
	growHoop(ring, st, 0.5, 14 * s)
	if ctx.q >= 1 then
		Kit.softRing(ctx, p, 2 * s, 15 * s, ctx.c1, 0.55, { alpha = 0.45 })
	end
	if big ~= "big" or ctx.q >= 1 then
		local up, ust = hoop(ctx, facing(ctx.tgt(), ctx.dir), 1.5 * s, WHITE, 0.06, 0.45, 1)
		growHoop(up, ust, 0.35, 9 * s)
	end
end

-- Kantige Splitter in gleichmässigen Sektoren. Die Flugbahn endet wieder am
-- Boden, auch in Zeitlupe. Kein Gestein auf Wasser- oder Luftschauplätzen.
local function kickUp(ctx: any, p: Vector3, s: number, heavy: boolean)
	if ctx.q == 0 or ctx.arenaType == "Wasser" or ctx.arenaType == "Luft" then
		return
	end
	local n = ctx.n(if heavy then 9 else 5)
	local phase = rand() * TWO_PI
	for i = 1, n do
		local a = phase + (i + 0.35 * rand()) * TWO_PI / n
		local out = V3(math.cos(a), 0, math.sin(a))
		local size = (0.24 + rand() * 0.34) * s
		local lift = if heavy then 0.43 else 0.31
		local life = lift * (0.9 + rand() * 0.32)
		local tint = if i % 3 == 0 then ctx.c1:Lerp(WHITE, 0.28) else Color3.fromRGB(116, 77, 62):Lerp(Color3.fromRGB(243, 183, 116), rand())
		local chip = part(ctx, {
			Name = "ImpactChip", Size = V3(1.22, 0.8, 1) * size,
			CFrame = CF(p + out * (1.05 * s) + Vector3.yAxis * size) * CFrame.Angles(0.25, -a, 0.3),
			Color = tint, Life = life + 0.06,
		})
		local gravity = 54 * s
		local velocity = out * ((5.5 + rand() * 4) * s) + Vector3.yAxis * (gravity * life * 0.5)
		Kit.toss(chip, velocity, life, gravity)
	end
end

-- ground-slam: helle Staubfontäne, Staubwolken und Splitter.
function Blocks.dust(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local cream = Color3.fromRGB(255, 245, 220)
	-- Fontäne: unten breit, oben haarfein, schiesst hoch und fällt zusammen
	local jet = Kit.streak(ctx, p + V3(0, 0.4, 0), p, 1.7 * s, cream, { life = 0.6, tail = 0.05, glow = false })
	Kit.animate(jet.part, 0.13, function(e: number)
		Kit.setStreak(jet, p + V3(0, 0.4 + 5.2 * s * e, 0), nil)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
		Kit.streakOut(jet, 0.22)
	end)
	local flat, fst = hoop(ctx, CF(p + V3(0, 0.1, 0)), 2 * s, Color3.fromRGB(255, 240, 210), 0.14, 0.1, 1)
	growHoop(flat, fst, 0.3, 9 * s)
	cloud(ctx, p + V3(0, 0.5, 0), 18, Color3.fromRGB(150, 130, 110), 1.5 * s, 3.5 * s, {
		Lifetime = NumberRange.new(0.7, 1.2),
		Speed = NumberRange.new(4 * s, 9 * s),
		SpreadAngle = Vector2.new(85, 15),
		Drag = 3,
	})
	kickUp(ctx, p, s, true)
end

-- fireball (Explosion): weisser Blitz in der Mitte, Farbball dehnt sich weich aus, Funken fliegen im Bogen,
-- Rauch steigt langsam auf und vergeht.
function Blocks.explosion(ctx: any)
	local s = ctx.s
	local p = ctx.tgt()
	Kit.flash(ctx, p, 6 * s, ctx.c1, 0.16)
	Kit.glow(ctx, p, 9 * s, ctx.c1, { life = 0.5, from = 0.2, to = 1.15, peak = 0.3, color2 = ctx.c2, core = false, alpha = 0.05 })
	Kit.glow(ctx, p, 5 * s, ctx.c1:Lerp(WHITE, 0.6), { life = 0.3, from = 0.3, to = 1.1, peak = 0.3 })
	Kit.sparks(ctx, p, 30, ctx.c1, { speed = 22 * s, life = 0.75, size = 0.6 * s, color2 = ctx.c2, gravity = 28 * s })
	if ctx.q >= 1 then
		cloud(ctx, p, 10, Color3.fromRGB(60, 50, 45), 3 * s, 6.5 * s, {
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(2 * s, 5 * s),
			Acceleration = V3(0, 3 * s, 0),
		})
	end
	lightAt(ctx, p, ctx.c1, 30 * s, 0.6, 6)
end

-- frost-nova: Eisscheibe am Boden, Kristallkranz wächst um das Ziel, Frostfunken und Glitzern.
function Blocks.nova(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	Kit.flash(ctx, ctx.tgt(), 5 * s, ctx.c2, 0.16)
	local plate = part(ctx, {
		Shape = Enum.PartType.Cylinder,
		Size = V3(0.2, 1 * s, 1 * s),
		CFrame = CF(p + V3(0, 0.12, 0)) * CFrame.Angles(0, 0, PI * 0.5),
		Color = ctx.c1,
		Material = Enum.Material.Glass,
		Transparency = 0.2,
		FadeIn = 0.05,
		Life = 1.8,
	})
	tween(plate, 0.25, { Size = V3(0.2, 10 * s, 10 * s) }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	ctx.later(1.1, function()
		Kit.fade({ plate }, 0.5)
	end)
	Kit.softRing(ctx, p + V3(0, 0.2, 0), 2 * s, 12 * s, ctx.c2, 0.5, { alpha = 0.3 })
	local count = ctx.n(12)
	for i = 1, count do
		local a = i * TWO_PI / count
		local base = p + V3(math.cos(a), 0, math.sin(a)) * 4.6 * s
		ctx.later(0.05 + i * 0.012, function()
			local h = (1.4 + rand() * 1.4) * s
			local list = spike(ctx, base, V3(math.cos(a) * 0.35, 1, math.sin(a) * 0.35), h, 0.45 * s, ctx.c2, Enum.Material.Glass, 1.8)
			riseSpike(ctx, list, h, 0.85, 0.2)
			if ctx.q >= 1 and i % 4 == 0 then
				Kit.star(ctx, base + V3(0, h, 0), 1.3 * s, WHITE, { life = 0.4, white = false, spin = 120 })
			end
		end)
	end
	Kit.sparks(ctx, ctx.tgt(), 20, ctx.c2, { speed = 10 * s, life = 0.9, size = 0.45 * s, color2 = WHITE, gravity = 8 * s })
end

-- earth-spikes (am Ziel): ein Kranz Stacheln bricht unter dem Ziel hervor.
function Blocks.spikeBurst(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local count = ctx.n(7)
	for i = 1, count do
		local a = i * TWO_PI / count + rand() * 0.4
		local base = p + V3(math.cos(a), 0, math.sin(a)) * (1 + rand() * 2) * s
		local h = (2.5 + rand() * 2.5) * s
		local list = spike(ctx, base, V3(math.cos(a) * 0.4, 1, math.sin(a) * 0.4), h, 1 * s, ctx.c1, Enum.Material.Slate, 2)
		riseSpike(ctx, list, h, 0.8)
	end
	Blocks.dust(ctx)
end

-- Die Kampf-Kamera steht schräg über der Arena. Dünne Bögen in Laufrichtung
-- verschwinden im Körper oder kippen beim Seitenwechsel auf die Kante. Wir
-- legen die Schnitte auf die sichtbare Seite, bei jedem Treffer neu.
local function impactPlane(ctx: any, pos: Vector3): CFrame
	local camera = workspace.CurrentCamera
	if not camera then
		return CFrame.lookAt(pos, pos - ctx.dir)
	end
	local cf = camera.CFrame
	local toward = cf.Position - pos
	local depth = math.min(ctx.tgtHeight * 0.38, toward.Magnitude * 0.12)
	if depth > 0.001 then
		pos += toward.Unit * depth
	end
	return CF(pos) * cf.Rotation
end

-- Der breite Ansatz zieht der Spitze hinterher. Ein schmaler farbiger Grat
-- bleibt noch kurz stehen, wenn die weisse Klinge schon vorbeigezogen ist.
local function cut(ctx: any, frame: CFrame, radius: number, span: number, width: number, tint: Color3, heavy: boolean)
	local pivot = frame * CF(-radius, 0, 0)
	local sweep = span * 0.52
	local start = pivot * CFrame.Angles(0, 0, sweep)
	local blade = Kit.arc(ctx, start, radius, span, -span, width, tint, {
		mode = "blade", life = 0.55, glow = if heavy then ctx.q >= 1 else ctx.q == 2,
	})
	local speed = if heavy then 0.105 else 0.077
	Kit.setWidth(blade, 0.18)
	Kit.animate(blade.part, speed, function(e: number, k: number)
		Kit.setWidth(blade, math.min(0.18 + k * 2.6, 1))
		blade.part.CFrame = pivot * CFrame.Angles(0, 0, sweep * (1 - e))
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
		Kit.wipe(blade, if heavy then 0.23 else 0.16)
	end)
	if heavy and ctx.q >= 1 then
		local edge = Kit.arc(ctx, pivot, radius + width * 0.52, span * 0.83, -span * 0.95,
			width * 0.19, ctx.c2, { mode = "moon", glow = false, core = false })
		Kit.wipe(edge, 0.29)
	end
end

-- katana-combo: zwei gegenläufige Schrägschnitte, dann ein breiter Querschlag.
function Blocks.slash(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 2), 1, 5)
	local angles = { -0.83, 0.83, 1.66, -0.52, 1.23 }
	for i = 1, n do
		ctx.later((i - 1) * 0.077, function()
			local cf = impactPlane(ctx, ctx.tgt() - ctx.dir * (ctx.tgtReach * 0.24))
			local last = i == n
			local tint = if i % 2 == 0 then ctx.c1:Lerp(ctx.c2, 0.72) else ctx.c1
			cut(ctx, cf * CFrame.Angles(0, 0, angles[i]), 3.75 * s, 0.94, (if last then 1 else 0.76) * s, tint, true)
			if last then
				Kit.star(ctx, cf.Position, 3.2 * s, tint, { life = 0.24, spin = 125 })
				if ctx.q >= 1 then
					Kit.sparks(ctx, cf.Position, 11, tint, { color2 = ctx.c2, speed = 16 * s, size = 0.4 * s, life = 0.36, gravity = 17 * s })
				end
			end
		end)
	end
end

-- rapier-flurry: schnelle spitze Stich-Linien, ein Glanzpunkt an jeder Spitze und Funken am Ziel.
function Blocks.sparks(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 3), 1, 6)
	for i = 1, n do
		ctx.later((i - 1) * 0.05, function()
			local c = ctx.tgt() + randDir() * 1 * s
			local from = c - ctx.dir * 4 * s + randDir() * 0.6 * s
			local line = Kit.streak(ctx, from, c, 0.38 * s, ctx.c1, { life = 0.4, glow = ctx.q >= 2 })
			ctx.later(0.05, function()
				Kit.streakOut(line, 0.12)
			end)
			Kit.star(ctx, c, 2 * s, ctx.c1, { life = 0.2 })
		end)
	end
	Kit.sparks(ctx, ctx.tgt(), 14, ctx.c1, { speed = 15 * s, life = 0.45, size = 0.4 * s, spread = 75, dir = -ctx.dir, gravity = 24 * s })
end

-- electrified: dünne Blitzranken umzucken das Ziel eine Weile, das Ziel glimmt dabei.
function Blocks.shock(ctx: any)
	local s = ctx.s
	local half = math.max(ctx.tgtHeight * 0.6, 2.2 * s)
	local nextBolt = 0
	if ctx.q >= 1 then
		Kit.glow(ctx, ctx.tgt(), ctx.tgtHeight * 1.6, ctx.c1, { life = 0.7, hold = true, alpha = 0.4, from = 0.8, to = 1.1, core = false, follow = ctx.tgt })
	end
	ctx.step(function(_dt: number, t: number)
		if t >= nextBolt then
			nextBolt = t + 0.05
			local c = ctx.tgt()
			local a = c + randDir() * half
			Kit.lightning(ctx, a, c + randDir() * half, if rand() < 0.4 then WHITE else ctx.c1, 0.2 * s, 0.9 * s, 0.12, { branch = false })
		end
		return t < 0.65
	end)
	lightAt(ctx, ctx.tgt(), ctx.c1, 18 * s, 0.6, 4)
end

-- awakening-burst (Höhepunkt): riesiger Stern, Lichtblitz, Druckring und danach Flammen.
function Blocks.burst(ctx: any)
	Blocks.star(ctx, "big")
	local s = ctx.s
	local p = ctx.tgt()
	Kit.glow(ctx, p, 11 * s, WHITE, { life = 0.3, from = 0.2, to = 1.2, peak = 0.3, core = false })
	Kit.softRing(ctx, facing(p, ctx.dir), 2 * s, 13 * s, ctx.c1, 0.4, { alpha = 0.3 })
	lightAt(ctx, p, ctx.c1, 40, 0.8, 8)
	Blocks.flames(ctx)
end

-- Wasserspritzer: Tropfen fliegen im Bogen, Ring am Boden, feiner Sprühnebel.
function Blocks.splash(ctx: any)
	local s = ctx.s
	local p = ctx.tgt()
	Kit.sparks(ctx, p, 26, ctx.c1, { speed = 17 * s, life = 0.8, size = 0.65 * s, spread = 65, dir = Vector3.yAxis, gravity = 38 * s, color2 = WHITE, le = 0.45 })
	local ground = ctx.ground() + V3(0, 0.1, 0)
	local ring, st = hoop(ctx, CF(ground), 2 * s, ctx.c1, 0.1, 0.1, 1)
	growHoop(ring, st, 0.45, 10 * s)
	if ctx.q >= 1 then
		Kit.softRing(ctx, ground, 2 * s, 11 * s, ctx.c1:Lerp(WHITE, 0.4), 0.5, { alpha = 0.45 })
		cloud(ctx, p, 6, ctx.c1:Lerp(WHITE, 0.6), 1.6 * s, 3.2 * s, {
			Lifetime = NumberRange.new(0.5, 0.8),
			Speed = NumberRange.new(2 * s, 5 * s),
			LightEmission = 0.4,
		})
	end
end

-- Wassersäule: runder Geysir bricht unter dem Ziel hervor, Schaum oben, fällt zur dünnen Säule zusammen.
function Blocks.geyser(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local h = ctx.tgtHeight + 10 * s
	local base = p + V3(0, 0.1, 0)
	-- Säule: unten breit, oben weich auslaufend; aussen Wasserfarbe, innen heller Schaumkern
	local col = Kit.streak(ctx, base, base, 3.6 * s, ctx.c1, { life = 1.6, tail = 0.45, glow = false })
	for i, e in col.beams do
		e.beam.Transparency = seq({ { 0, 1 }, { 0.12, if i == 1 then 0.25 else 0.1 }, { 1, if i == 1 then 0.15 else 0.3 } })
		e.beam.LightEmission = 0.5
	end
	Kit.animate(col.part, 0.18, function(e: number)
		Kit.setStreak(col, base + V3(0, h * e, 0), nil)
	end, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	-- Schaumkrone und Sprühregen
	ctx.later(0.14, function()
		Kit.sparks(ctx, p + V3(0, h, 0), 18, ctx.c1, { speed = 12 * s, life = 0.8, size = 0.6 * s, spread = 80, dir = Vector3.yAxis, gravity = 34 * s, color2 = WHITE, le = 0.5 })
		Kit.glow(ctx, p + V3(0, h, 0), 5 * s, ctx.c1:Lerp(WHITE, 0.6), { life = 0.4, alpha = 0.3, core = false })
	end)
	ctx.later(0.45, function()
		Kit.streakOut(col, 0.4)
	end)
	Blocks.splash(ctx)
end

-- Bildschirmblitz in der Effekt-Farbe (nur Teilnehmer, unter der HUD), dezent.
function Blocks.flash(ctx: any)
	if not ctx.screen then
		return
	end
	local gui = overlay()
	if gui == nil then
		return
	end
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = ctx.c1:Lerp(WHITE, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	Kit.life(f, 0.5)
	tween(f, 0.03, { BackgroundTransparency = 0.62 }, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, function()
		tween(f, 0.32, { BackgroundTransparency = 1 })
	end)
end

function Blocks.light(ctx: any)
	lightAt(ctx, ctx.tgt(), ctx.c1, 26 * ctx.s, 0.5, 6)
end

-- Grosse Schockwelle über die halbe Arena (Stufe 4 und 5).
function Blocks.bigRing(ctx: any)
	Blocks.ring(ctx, "big")
end

--- Kleine Treffer-Effekte: Grösse richtet sich auch nach dem Ziel (sonst verschwinden sie bei kleinen Stufen im
--- Körper), und sie sitzen an der dem Angreifer zugewandten Seite des Ziels statt in dessen Mitte.
local function mini(ctx: any): (number, Vector3)
	return math.max(ctx.s, ctx.tgtHeight * 0.28), ctx.tgt() - ctx.dir * ctx.tgtReach * 0.7
end

-------------------------------------------------------------------------------- MINI (Normalangriff)

-- Zwei gebogene Kiefer mit versetzten, keilförmigen Zähnen. Die Positionen
-- der Zähne folgen dem Bogen, und beim Zuschnappen blitzt die Naht kurz auf.
function Blocks.bite(ctx: any)
	local s, c = mini(ctx)
	local plane = impactPlane(ctx, c) * CFrame.Angles(0, 0, -0.16)
	local tint = if ctx.c1 == WHITE then Color3.fromRGB(255, 145, 57) else ctx.c1
	local count = if ctx.q == 0 then 2 elseif ctx.q == 1 then 3 else 4
	for side = -1, 1, 2 do
		local function pose(gap: number): CFrame
			return plane * CF(0, side * (gap - 1.2) * s, 0) * CFrame.Angles(0, 0, side * PI * 0.5)
		end
		local closed = pose(0)
		local open = pose(0.83)
		local jaw = Kit.arc(ctx, open, 2 * s, -0.78, 0.78, 0.37 * s, tint, { mode = "moon", life = 0.42, glow = ctx.q == 2 })
		local teeth = {}
		for i = 1, count do
			local angle = ((i - 0.5) / count - 0.5) * 1.34 + 0.045
			local length = (0.77 - math.abs(angle) * 0.41) * s
			-- Der Keil hat die Spitze bei -Z. Im lokalen Raum des Bogens
			-- weist sie nach innen (-X); rechts und links spiegeln sich.
			local base = CFrame.Angles(0, 0, angle) * CF(2 * s - length * 0.5, 0, 0)
			local offset = base * CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, -Vector3.yAxis, Vector3.xAxis)
			local tooth = part(ctx, {
				Class = "WedgePart", Name = "Fang", CFrame = open * offset,
				Size = V3(0.14 * s, 0.34 * s, length), Color = tint:Lerp(WHITE, 0.8),
				Life = 0.36,
			})
			table.insert(teeth, { part = tooth, offset = offset })
		end
		Kit.animate(jaw.part, 0.24, function(_, k: number)
			local close = math.min(k * 3, 1)
			local fade = math.clamp((k - 0.4) / 0.6, 0, 1)
			local cf = open:Lerp(closed, close * close) + plane.UpVector * (side * fade * fade * 0.42 * s)
			jaw.part.CFrame = cf
			Kit.setWidth(jaw, 1 - fade)
			for _, tooth in teeth do
				tooth.part.CFrame = cf * tooth.offset
				tooth.part.Transparency = fade
			end
		end)
	end
	ctx.later(0.08, function()
		Kit.flash(ctx, plane.Position, 2.3 * s, tint, 0.13)
		if ctx.q >= 1 then
			Kit.sparks(ctx, plane.Position, 7, tint, { speed = 10 * s, life = 0.27, size = 0.35 * s, gravity = 15 * s })
		end
	end)
end

-- Kratzer: drei versetzte, parallele Schnitte, der mittlere ist am längsten.
function Blocks.claw(ctx: any)
	local s, c = mini(ctx)
	local plane = impactPlane(ctx, c) * CFrame.Angles(0, 0, 0.52)
	local tint = if ctx.c1 == WHITE then Color3.fromRGB(255, 88, 86) else ctx.c1
	for i = -1, 1 do
		ctx.later((i + 1) * 0.024, function()
			local cf = plane * CF(i * 0.55 * s, -i * 0.18 * s, 0)
			cut(ctx, cf, 3.4 * s, if i == 0 then 0.56 else 0.44, 0.415 * s, tint, false)
		end)
	end
end

-- Dumpfer Aufprall: kleiner Ring und Staubwölkchen.
function Blocks.thud(ctx: any)
	local s = mini(ctx)
	local p = ctx.ground()
	kickUp(ctx, p, s * 0.84, false)
	local ring, st = hoop(ctx, CF(p + V3(0, 0.15, 0)), 1 * s, ctx.c1, 0.12, 0.15, 0.6)
	growHoop(ring, st, 0.3, 5 * s)
	if ctx.q >= 1 then
		Kit.softRing(ctx, p + V3(0, 0.12, 0), 1 * s, 5.5 * s, ctx.c1, 0.35, { alpha = 0.55 })
	end
	cloud(ctx, p + V3(0, 0.4, 0), 8, Color3.fromRGB(160, 140, 120), 1 * s, 2 * s, {
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(3 * s, 5 * s),
		SpreadAngle = Vector2.new(80, 10),
	})
end

-- Kleiner Funkenschlag: Lichtpunkt und Funken, die im Bogen fallen.
function Blocks.spark(ctx: any)
	local s, c = mini(ctx)
	Kit.flash(ctx, c, 1.4 * s, ctx.c1, 0.12)
	Kit.sparks(ctx, c, 10, ctx.c1, { speed = 11 * s, life = 0.4, size = 0.34 * s, spread = 70, dir = -ctx.dir, gravity = 26 * s })
end

-- Federn (Vögel, gefiederte Jäger): weiche Flocken trudeln herab.
function Blocks.feathers(ctx: any)
	flecks(ctx, ctx.tgt(), 10, ctx.c1:Lerp(WHITE, 0.3), WHITE, 0.7 * ctx.s, 6 * ctx.s, 180)
end

-- Blätter (Pflanzenfresser, Dschungel): kleine Flocken wirbeln schnell.
function Blocks.leaves(ctx: any)
	flecks(ctx, ctx.tgt(), 12, ctx.c1, ctx.c2, 0.55 * ctx.s, 8 * ctx.s, 320)
end

-- Luftblasen (Wassertiere): kleine Ringe steigen auf.
function Blocks.bubbles(ctx: any)
	local s = ctx.s
	puff(ctx, ctx.tgt(), 14, {
		Texture = TEX.ring,
		Color = cs(ctx.c1:Lerp(WHITE, 0.4), WHITE),
		Size = ns(0.5 * s, 1 * s),
		Transparency = seq({ { 0, 1 }, { 0.15, 0.1 }, { 0.8, 0.3 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(2 * s, 5 * s),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = V3(0, 8, 0),
		LightEmission = 0.4,
		EmissionDirection = Enum.NormalId.Top,
	})
end

-- Stoss (Kopfstoss, Rammen): Druckring vor dem Ziel und drei Luftlinien, die hinter dem Ziel weiterschiessen.
function Blocks.push(ctx: any)
	local s, c = mini(ctx)
	local ring, st = hoop(ctx, facing(c, ctx.dir), 0.8 * s, ctx.c1, 0.1, 0.1, 0.6)
	growHoop(ring, st, 0.26, 4.2 * s)
	local side = ctx.dir:Cross(Vector3.yAxis)
	for i = -1, 1 do
		local from = c + side * i * 0.7 * s + V3(0, (1 - math.abs(i)) * 0.5 * s, 0)
		local line = Kit.streak(ctx, from, from, 0.32 * s, ctx.c1:Lerp(WHITE, 0.5), { life = 0.5, glow = false })
		local out = (ctx.dir + side * i * 0.35).Unit
		Kit.animate(line.part, 0.16, function(e: number)
			Kit.setStreak(line, from + out * 1.2 * s * e, from + out * 3.6 * s * e)
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
			Kit.streakOut(line, 0.12)
		end)
	end
end

-- Schlag von oben (Hals): dicke Linie fällt senkrecht aufs Ziel, flacher Ring am Boden.
function Blocks.drop(ctx: any)
	local s, c = mini(ctx)
	local top = c + V3(0, 5 * s, 0)
	local line = Kit.streak(ctx, top, top, 0.7 * s, ctx.c1, { life = 0.5, glow = ctx.q >= 2 })
	Kit.animate(line.part, 0.09, function(e: number)
		Kit.setStreak(line, nil, top:Lerp(c, e))
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In, function()
		Kit.streakOut(line, 0.14)
		local ring, st = hoop(ctx, CF(ctx.ground() + V3(0, 0.15, 0)), 1 * s, ctx.c1, 0.1, 0.1, 0.6)
		growHoop(ring, st, 0.3, 4.5 * s)
		Kit.flash(ctx, c, 1.6 * s, ctx.c1, 0.12)
	end)
end

-- Picken: n schnelle, kurze Stiche schräg von oben, je ein Glanzpunkt (Takt: 0,11 s).
function Blocks.peck(ctx: any, count: string?)
	local s = mini(ctx)
	local n = math.clamp(math.floor(tonumber(count) or 1), 1, 3)
	local side = ctx.dir:Cross(Vector3.yAxis)
	for i = 1, n do
		ctx.later((i - 1) * 0.11, function()
			local _, at = mini(ctx)
			local c = at + side * (i - (n + 1) / 2) * 0.5 * s
			local from = c - ctx.dir * 1.6 * s + V3(0, 2.2 * s, 0)
			local line = Kit.streak(ctx, from, c, 0.26 * s, ctx.c1:Lerp(WHITE, 0.4), { life = 0.3, glow = false })
			ctx.later(0.04, function()
				Kit.streakOut(line, 0.1)
			end)
			Kit.star(ctx, c, 1.3 * s, ctx.c1, { life = 0.18 })
		end)
	end
end

-- Schwung (Schwanz, Kopf, Tritt): eine Sichel zieht in eine Richtung durchs Ziel ("r", "l", "up", "down").
function Blocks.sweep(ctx: any, way: string?)
	local s, c = mini(ctx)
	local roll = if way == "up" then PI * 0.5 elseif way == "down" then -PI * 0.5 elseif way == "l" then PI else 0
	local radius = 2.6 * s
	local cf = CFrame.lookAt(c, c - ctx.dir) * CFrame.Angles(0, 0, roll) * CF(0, -radius, 0)
	local span = PI * 0.7
	local moon = Kit.arc(ctx, cf, radius, PI * 0.5 - span * 0.5, PI * 0.5 + span * 0.5, 0.55 * s, ctx.c1, { mode = "moon", life = 0.5, glow = ctx.q >= 1 })
	Kit.setWidth(moon, 0)
	Kit.animate(moon.part, 0.13, function(e: number, k: number)
		Kit.setWidth(moon, math.min(k / 0.3, 1))
		moon.part.CFrame = cf * CFrame.Angles(0, 0, 0.7 - e * 1.4)
	end, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, function()
		Kit.streakOut(moon, 0.16)
	end)
end

-- Stich (Horn, Dorn, Daumenkralle): n parallele spitze Linien stossen vom Angreifer ins Ziel, Lichtpunkt an der Spitze.
function Blocks.jab(ctx: any, count: string?)
	local s, at = mini(ctx)
	local n = math.clamp(math.floor(tonumber(count) or 1), 1, 3)
	local side = ctx.dir:Cross(Vector3.yAxis)
	for i = 1, n do
		local tip = at + side * (i - (n + 1) / 2) * 0.8 * s
		local from = tip - ctx.dir * 3.2 * s
		local line = Kit.streak(ctx, from, from, (if n == 1 then 0.5 else 0.34) * s, ctx.c1, { life = 0.4, glow = ctx.q >= 2 })
		Kit.animate(line.part, 0.07, function(e: number)
			Kit.setStreak(line, nil, from:Lerp(tip, e))
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.In, function()
			Kit.streakOut(line, 0.12)
			Kit.flash(ctx, tip, 1.1 * s, ctx.c1, 0.1)
		end)
	end
end

-- Schritte (Trampeln, Hüpfen): n kleine Tritt-Ringe mit Staub laufen im Takt (0,09 s) aufs Ziel zu.
function Blocks.steps(ctx: any, count: string?)
	local s = mini(ctx)
	local n = math.clamp(math.floor(tonumber(count) or 2), 1, 4)
	local side = ctx.dir:Cross(Vector3.yAxis)
	for i = 1, n do
		ctx.later((i - 1) * 0.09, function()
			local p = ctx.ground() - ctx.dir * (n - i) * 1.1 * s + side * (if i % 2 == 0 then 0.5 else -0.5) * s
			local ring, st = hoop(ctx, CF(p + V3(0, 0.15, 0)), 0.6 * s, ctx.c1, 0.12, 0.15, 0.5)
			growHoop(ring, st, 0.22, 2.4 * s)
			cloud(ctx, p + V3(0, 0.3, 0), 3, Color3.fromRGB(160, 140, 120), 0.6 * s, 1.3 * s, {
				Lifetime = NumberRange.new(0.3, 0.5),
				Speed = NumberRange.new(2 * s, 4 * s),
				SpreadAngle = Vector2.new(70, 10),
			})
		end)
	end
end

-- Wellen (flacher Schlag): n Ringe laufen nacheinander (Takt 0,1 s) vom Ziel über den Boden.
function Blocks.ripple(ctx: any, count: string?)
	local s = mini(ctx)
	local n = math.clamp(math.floor(tonumber(count) or 2), 1, 4)
	for i = 1, n do
		ctx.later((i - 1) * 0.1, function()
			local ring, st = hoop(ctx, CF(ctx.ground() + V3(0, 0.15, 0)), 1 * s, if i % 2 == 0 then WHITE else ctx.c1, 0.1, 0.15, 0.7)
			growHoop(ring, st, 0.36, (4 + i * 1.6) * s)
		end)
	end
	if ctx.q >= 1 then
		Kit.softRing(ctx, ctx.ground() + V3(0, 0.12, 0), 1 * s, 6 * s, ctx.c1, 0.4, { alpha = 0.6 })
	end
end

-- Splitter (Panzer, Keule): Lichtpunkt und runde Brocken, die im Bogen wegspringen.
function Blocks.chip(ctx: any)
	local s, c = mini(ctx)
	Kit.flash(ctx, c, 1.5 * s, ctx.c1, 0.12)
	for _ = 1, ctx.n(6) do
		local bit = part(ctx, { Shape = Enum.PartType.Ball, Size = V3(0.28, 0.28, 0.28) * s, CFrame = CF(c), Color = ctx.c1:Lerp(Color3.fromRGB(120, 105, 90), 0.5), Material = Enum.Material.Slate, Life = 0.9 })
		local d = randDir(0.3)
		Kit.toss(bit, V3(d.X * 6 * s, (5 + rand() * 4) * s, d.Z * 6 * s) - ctx.dir * 2 * s, 0.55, 40 * s)
	end
	Kit.sparks(ctx, c, 6, ctx.c1, { speed = 9 * s, life = 0.35, size = 0.3 * s, spread = 70, dir = -ctx.dir, gravity = 26 * s })
end

-------------------------------------------------------------------------------- AFTER (Nachglühen)

-- awakening-burst (Ende): Flammen flackern am Ziel, werden kleiner und erlöschen.
function Blocks.flames(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local holder = part(ctx, { Size = V3(3 * s, 0.3, 3 * s), CFrame = CF(p + V3(0, 0.3, 0)), Transparency = 1, Life = 2.2 })
	local fire = emitter(holder, {
		Texture = TEX.fire,
		Color = cs(ctx.c1:Lerp(WHITE, 0.4), ctx.c2),
		Size = seq({ { 0, 0.7 * s }, { 0.3, 1.7 * s }, { 1, 0.2 * s } }),
		Transparency = seq({ { 0, 1 }, { 0.15, 0.15 }, { 0.7, 0.45 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(3 * s, 6 * s),
		SpreadAngle = Vector2.new(12, 12),
		Rotation = NumberRange.new(0, 360),
		Rate = ctx.n(26),
		EmissionDirection = Enum.NormalId.Top,
		Enabled = true,
	})
	-- klingt aus: erst weniger, dann aus
	ctx.later(0.6, function()
		fire.Rate = ctx.n(10)
	end)
	ctx.later(1, function()
		fire.Enabled = false
	end)
	if ctx.q >= 1 then
		Kit.softRing(ctx, p + V3(0, 0.1, 0), 4 * s, 5 * s, ctx.c1, 1.3, { tex = TEX.glow, alpha = 0.5, color2 = ctx.c2 })
	end
end

function Blocks.smoke(ctx: any)
	cloud(ctx, ctx.tgt(), 10, Color3.fromRGB(70, 65, 60), 2.5 * ctx.s, 5 * ctx.s, {
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(1 * ctx.s, 3 * ctx.s),
		Acceleration = V3(0, 2, 0),
	})
end

function Blocks.mist(ctx: any)
	cloud(ctx, ctx.ground() + V3(0, 0.5, 0), 14, ctx.c1, 3 * ctx.s, 5 * ctx.s, {
		Transparency = seq({ { 0, 1 }, { 0.2, 0.55 }, { 0.6, 0.7 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(1 * ctx.s, 2 * ctx.s),
		SpreadAngle = Vector2.new(180, 5),
		LightEmission = 0.2,
	})
end

-- Funkeln: kleine Sterne glimmen auf und steigen.
function Blocks.sparkles(ctx: any)
	local s = ctx.s
	puff(ctx, ctx.tgt(), 20, {
		Texture = TEX.star,
		Color = cs(ctx.c1, ctx.c2),
		Size = seq({ { 0, 0 }, { 0.25, 0.7 * s }, { 0.5, 0.35 * s }, { 0.75, 0.6 * s }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(2 * s, 6 * s),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, 3, 0),
		Drag = 1.5,
		Rotation = NumberRange.new(0, 360),
	})
end

-- Glühender Boden, der langsam erkaltet.
function Blocks.glow(ctx: any)
	local s = ctx.s
	Kit.softRing(ctx, ctx.ground() + V3(0, 0.1, 0), 5.5 * s, 7 * s, ctx.c1, 2.2, { tex = TEX.glow, alpha = 0.35, color2 = Color3.fromRGB(90, 35, 20) })
end

-- Secret: Regenbogen-Glitzer (Stil-Guide: Regenbogenrand, Glitzer).
function Blocks.rainbow(ctx: any)
	local s = ctx.s
	for i = 0, 5 do
		ctx.later(i * 0.05, function()
			puff(ctx, ctx.tgt(), 6, {
				Texture = TEX.star,
				Color = cs(Color3.fromHSV(i / 6, 0.8, 1)),
				Size = seq({ { 0, 0 }, { 0.2, 0.9 * s }, { 1, 0 } }),
				Lifetime = NumberRange.new(0.8, 1.3),
				Speed = NumberRange.new(6 * s, 12 * s),
				SpreadAngle = Vector2.new(180, 180),
				Drag = 2,
				Rotation = NumberRange.new(0, 360),
			})
		end)
	end
end

-------------------------------------------------------------------------------- Treffer-Arten
local SHIELD = Color3.fromRGB(120, 255, 160)

-- Blockiert: der Angriff prallt sichtbar an einem Schild vor dem Ziel ab (grüne Ringe, Funken zurück zum
-- Angreifer, Abpraller zur Seite).
function Blocks.deflect(ctx: any)
	local s = ctx.s
	local p = ctx.tgt() - ctx.dir * ctx.tgtReach * 0.6
	local face = facing(p, ctx.dir)
	local outer, ost = hoop(ctx, face, 1.5 * s, SHIELD, 0.09, 0, 0.8)
	growHoop(outer, ost, 0.32, 6.5 * s)
	local inner, ist = hoop(ctx, face, 0.8 * s, WHITE, 0.07, 0.1, 0.8)
	growHoop(inner, ist, 0.24, 4 * s)
	Kit.softRing(ctx, face, 3 * s, 6 * s, SHIELD, 0.4, { tex = TEX.glow, alpha = 0.45 })
	Kit.flash(ctx, p, 2.4 * s, SHIELD, 0.14)
	Kit.sparks(ctx, p, 16, SHIELD, { speed = 18 * s, life = 0.45, size = 0.42 * s, spread = 55, dir = -ctx.dir, gravity = 22 * s, color2 = WHITE })
	-- Abpraller: kurze spitze Linien, die schräg zurück wegspringen
	for _ = 1, ctx.n(4) do
		local d = (-ctx.dir + randDir() * 0.9).Unit
		local ray = Kit.streak(ctx, p, p + d * 0.5 * s, 0.32 * s, WHITE, { life = 0.4, glow = false })
		Kit.animate(ray.part, 0.12, function(e: number)
			Kit.setStreak(ray, p + d * 2.2 * s * e, p + d * (0.5 + 4.5 * e) * s)
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
			Kit.streakOut(ray, 0.1)
		end)
	end
end

-- Krit: härter und heller – weisser Blitz, langer Kreuz-Stern, schneller Funkenkranz.
function Blocks.crit(ctx: any)
	local s = ctx.s
	local c = ctx.tgt()
	Kit.flash(ctx, c, 7 * s, WHITE, 0.14)
	Kit.star(ctx, c, 9 * s, ctx.c1:Lerp(WHITE, 0.5), { life = 0.38, spin = 0 })
	local right = ctx.dir:Cross(Vector3.yAxis)
	for i, d in { right, Vector3.yAxis, (right + Vector3.yAxis).Unit, (right - Vector3.yAxis).Unit } do
		local len = (if i <= 2 then 7 else 4) * s
		for sign = -1, 1, 2 do
			local ray = Kit.streak(ctx, c, c, 0.45 * s, WHITE, { life = 0.4, glow = ctx.q >= 2, core = false })
			Kit.animate(ray.part, 0.08, function(e: number)
				Kit.setStreak(ray, c + d * sign * len * e, nil)
			end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
				Kit.streakOut(ray, 0.2)
			end)
		end
	end
	Kit.sparks(ctx, c, 22, WHITE, { speed = 30 * s, life = 0.32, size = 0.45 * s, color2 = ctx.c1, gravity = 10 * s })
	lightAt(ctx, c, WHITE, 28 * s, 0.4, 7)
end

-- Ausgewichen: der Angriff geht ins Leere – Luftzug-Linien schiessen neben dem Ziel vorbei, kein Einschlag.
function Blocks.whiff(ctx: any)
	local s = ctx.s
	local c = ctx.tgt()
	local pale = ctx.c1:Lerp(WHITE, 0.7)
	for i = 1, ctx.n(4) do
		local off = randDir() * 0.9 * s
		local from = c + off - ctx.dir * 3 * s
		local line = Kit.streak(ctx, from, from, 0.3 * s, pale, { life = 0.5, glow = false, core = false })
		Kit.animate(line.part, 0.16 + i * 0.01, function(e: number)
			Kit.setStreak(line, from + ctx.dir * 5 * s * math.max(e - 0.35, 0), from + ctx.dir * 9 * s * e)
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
			Kit.streakOut(line, 0.12)
		end)
	end
	if ctx.q >= 1 then
		cloud(ctx, ctx.ground() + V3(0, 0.4, 0), 4, Color3.fromRGB(200, 200, 200), 0.8 * s, 1.8 * s, {
			Lifetime = NumberRange.new(0.3, 0.5),
			Speed = NumberRange.new(4 * s, 7 * s),
			SpreadAngle = Vector2.new(25, 10),
		})
	end
end

--- Gruppen: welcher Baustein in welche Phase gehört.
Blocks.GROUP = {
	aura = "charge", orb = "charge", suck = "charge", sigil = "charge", warp = "charge", rail = "charge",
	embers = "charge", frost = "charge", storm = "charge", roarWave = "charge",
	beam = "travel", comet = "travel", missiles = "travel", bolt = "travel", blades = "travel", tracer = "travel",
	spikes = "travel", crack = "travel", wave = "travel", meteor = "travel", chain = "travel", breath = "travel",
	quake = "travel", spiral = "travel",
	frame = "impact", star = "impact", ring = "impact", dust = "impact", explosion = "impact", nova = "impact",
	spikeBurst = "impact", slash = "impact", sparks = "impact", shock = "impact", burst = "impact", splash = "impact",
	geyser = "impact", flash = "impact", light = "impact", bigRing = "impact",
	bite = "impact", claw = "impact", thud = "impact", spark = "impact", feathers = "impact", leaves = "impact",
	bubbles = "impact",
	push = "impact", drop = "impact", peck = "impact", sweep = "impact", jab = "impact", steps = "impact",
	ripple = "impact", chip = "impact",
	flames = "after", smoke = "after", mist = "after", sparkles = "after", glow = "after", rainbow = "after",
} :: { [string]: string }

--- Treffer-Arten (AttackFx spielt sie selbst; stehen nicht in Rezepten).
Blocks.HIT_KIND = { deflect = "Blockiert", crit = "Krit", whiff = "Ausgewichen" } :: { [string]: string }

--- Flugzeit je Reise-Baustein (Sekunden vor dem Einschlag, in denen er startet).
Blocks.TRAVEL_TIME = {
	beam = 0.22, comet = 0.45, missiles = 0.5, bolt = 0.25, blades = 0.4, tracer = 0.1, spikes = 0.45, crack = 0.4,
	wave = 0.5, meteor = 0.6, chain = 0.2, breath = 0.45, quake = 0.4, spiral = 0.45,
} :: { [string]: number }

--- Vorlage (GIF aus dem VFX-Ordner, docs/VFX.md) je Baustein, für die Galerie im Angriffs-Labor.
Blocks.TEMPLATE = {
	aura = "lightning-charge-aura", orb = "charge-shot", suck = "awakening-burst", sigil = "arcane-missiles",
	warp = "hyperspace-jump", rail = "railgun", beam = "energy-beam / red-laser-beam / void-beam / water-stream-beam / railgun",
	comet = "fireball", missiles = "arcane-missiles", bolt = "charge-shot", blades = "wind-blade-volley",
	tracer = "sniper-tracer", spikes = "earth-spikes", crack = "earthsplitter-cleave", frame = "anime-impact-frame",
	star = "anime-impact-frame", dust = "ground-slam", explosion = "fireball", nova = "frost-nova", frost = "frost-nova",
	spikeBurst = "earth-spikes", slash = "katana-combo", sparks = "rapier-flurry-orange", shock = "electrified",
	burst = "awakening-burst", flames = "awakening-burst", storm = "electrified", chain = "electrified",
	crit = "perfect-hit",
} :: { [string]: string }

return Blocks
