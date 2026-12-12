--!strict
--[[
	BattleUIController/AttackFxBlocks.luau – Effekt-Bausteine der Angriffe (Angriffsanimationen 11.12.2026).

	Nachbau der VFX-Vorlagen (GIF-Vorschauen, docs/VFX.md) ohne Assets: Neon-/ForceField-Teile, Beams, Trails,
	Partikel mit Roblox-eigenen Texturen, Licht und Tweens. Jeder Baustein ist eine Funktion
	    Blocks.<name>(ctx, arg?)
	ctx (aus AttackFx.luau):
	    ctx.folder         Ordner der Arena (alles wird beim Ende/Abbruch mit ihm bzw. ctx.bin entfernt)
	    ctx.q              Qualität 0 (Handy/niedrig) .. 2 (hoch); ctx.n(k) = Anzahl × Qualitätsfaktor
	    ctx.s              Grössenfaktor (aus Modellgrösse, Rezept, Stufe, Krit/Block)
	    ctx.c1, ctx.c2     Farben          ctx.src()  Weltpunkt der Quelle (Maul, Schwanz, Fuss …, bewegt sich mit)
	    ctx.tgt()          Mitte des Ziels   ctx.ground()  Boden unter dem Ziel   ctx.home()  Boden unter dem Angreifer
	    ctx.dur            Dauer (Aufladen: bis zum Abflug; Strahl: bis zum Einschlag)
	    ctx.add(inst)      merkt ein Objekt (Abbruch räumt es weg)   ctx.alive()  false nach Abbruch
	    ctx.step(fn)       Funktion je Frame (dt, t) bis sie false zurückgibt oder abgebrochen wird
	    ctx.later(sec, fn) verzögert, entfällt nach Abbruch     ctx.screen  Bildschirm-Effekte erlaubt (nur Teilnehmer)
	Gruppen (AttackFx ordnet die Rezept-Namen danach): CHARGE (Aufladen), TRAVEL (Strahl/Geschoss),
	IMPACT (am Ziel), AFTER (Nachglühen), MINI (kleine Effekte des Normalangriffs).
	Vorlage je Baustein: Kommentar über der Funktion (welches GIF, welche Teile davon).
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Blocks = {}

local V3 = Vector3.new
local CF = CFrame.new
local rand = math.random
local PI = math.pi
local TWO_PI = PI * 2

-- Roblox-eigene Partikel-Texturen (keine Asset-Uploads nötig)
local TEX = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	fireSpark = "rbxasset://textures/particles/fire_sparks_main.dds",
}
Blocks.TEX = TEX

local WHITE = Color3.new(1, 1, 1)

-------------------------------------------------------------------------------- Grundteile
local function part(ctx: any, props: { [string]: any }): BasePart
	local p: BasePart
	local class = props.Class or "Part"
	p = Instance.new(class) :: any
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Locked = true
	for k, v in props do
		if k ~= "Class" and k ~= "Life" then
			(p :: any)[k] = v
		end
	end
	p.Parent = ctx.folder
	ctx.add(p)
	Debris:AddItem(p, props.Life or 4)
	return p
end
Blocks.part = part

local function tween(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(inst, TweenInfo.new(math.max(seconds, 0.01), style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end
Blocks.tween = tween

local function ball(ctx: any, pos: Vector3, d: number, color: Color3, transparency: number?, life: number?): BasePart
	return part(ctx, {
		Shape = Enum.PartType.Ball,
		Size = V3(d, d, d),
		CFrame = CF(pos),
		Color = color,
		Transparency = transparency or 0,
		Life = life,
	})
end

--- Flache Scheibe/Ring (Zylinder mit Achse nach oben).
local function disc(ctx: any, pos: Vector3, diameter: number, thick: number, color: Color3, transparency: number?, life: number?): BasePart
	return part(ctx, {
		Shape = Enum.PartType.Cylinder,
		Size = V3(thick, diameter, diameter),
		CFrame = CF(pos) * CFrame.Angles(0, 0, PI * 0.5),
		Color = color,
		Transparency = transparency or 0,
		Life = life,
	})
end

--[[
	Hohler Leuchtring: unsichtbare flache Platte (Y-Achse = Normale) mit einem Kreis-Umriss als SurfaceGui auf
	beiden Seiten. Grösse über die Platte (X/Z = Durchmesser) tweenbar, der Ring wird dabei mit dicker (wie eine
	Schockwelle). width = Ringbreite als Anteil des Durchmessers.
]]
local function hoop(ctx: any, cf: CFrame, diameter: number, color: Color3, width: number?, transparency: number?, life: number?): (BasePart, { UIStroke })
	local p = part(ctx, { Size = V3(diameter, 0.05, diameter), CFrame = cf, Transparency = 1, Life = life })
	local w = math.clamp(width or 0.08, 0.01, 0.4)
	local strokes = {}
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 2
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(1 - 2 * w, 1 - 2 * w)
		f.BackgroundTransparency = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = f
		local st = Instance.new("UIStroke")
		st.Color = color
		st.Thickness = w * 256
		st.Transparency = transparency or 0
		st.Parent = f
		f.Parent = sg
		sg.Parent = p
		table.insert(strokes, st)
	end
	return p, strokes
end

--- Ring wachsen lassen (Durchmesser) und ausblenden.
local function growHoop(p: BasePart, strokes: { UIStroke }, seconds: number, diameter: number, goalCf: CFrame?)
	local goal: { [string]: any } = { Size = V3(diameter, 0.05, diameter) }
	if goalCf then
		goal.CFrame = goalCf
	end
	tween(p, seconds, goal)
	for _, st in strokes do
		tween(st, seconds, { Transparency = 1 })
	end
end

--- Ausrichtung für einen senkrechten Ring, dessen Normale in Richtung `dir` zeigt.
local function facing(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-PI * 0.5, 0, 0)
end

--- Gerader Balken von a nach b.
local function bar(ctx: any, a: Vector3, b: Vector3, width: number, color: Color3, transparency: number?, life: number?): BasePart
	local d = b - a
	local len = math.max(d.Magnitude, 0.05)
	return part(ctx, {
		Size = V3(width, width, len),
		CFrame = CFrame.lookAt((a + b) * 0.5, b),
		Color = color,
		Transparency = transparency or 0,
		Life = life,
	})
end

--- Unsichtbarer Träger mit Attachment (für Beams, Partikel).
local function anchorAt(ctx: any, pos: Vector3, life: number?): (BasePart, Attachment)
	local p = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos), Transparency = 1, Life = life })
	local a = Instance.new("Attachment")
	a.Parent = p
	return p, a
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.LightEmission = 1
	e.Texture = TEX.spark
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function ns(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end

local function cs(a: Color3, b: Color3?): ColorSequence
	return ColorSequence.new(a, b or a)
end

--- Partikel-Stoss an einem Punkt.
local function puff(ctx: any, pos: Vector3, count: number, props: { [string]: any })
	local holder, att = anchorAt(ctx, pos, 3)
	local e = emitter(att, props)
	e:Emit(ctx.n(count))
	Debris:AddItem(holder, 3)
end

--- Zufälliger Einheitsvektor (optional nach oben gewichtet).
local function randDir(up: number?): Vector3
	local v = V3(rand() * 2 - 1, (rand() * 2 - 1) + (up or 0), rand() * 2 - 1)
	if v.Magnitude < 1e-3 then
		return Vector3.yAxis
	end
	return v.Unit
end

local function flatDir(from: Vector3, to: Vector3): Vector3
	local d = to - from
	d = V3(d.X, 0, d.Z)
	if d.Magnitude < 1e-3 then
		return V3(1, 0, 0)
	end
	return d.Unit
end

--- Lichtblitz.
local function lightAt(ctx: any, pos: Vector3, color: Color3, range: number, seconds: number, brightness: number?)
	if ctx.q < 1 then
		return
	end
	local holder = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos), Transparency = 1, Life = seconds + 0.2 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(range, 60)
	light.Brightness = math.min(brightness or 4, 8) * 0.45 -- gedämpft: Modelle behalten ihre Farbe
	light.Shadows = false
	light.Parent = holder
	tween(light, seconds, { Brightness = 0 })
end
Blocks.lightAt = lightAt

--- Blitz als Zickzack-Kette aus dünnen Neon-Balken.
local function bolt(ctx: any, a: Vector3, b: Vector3, color: Color3, width: number, jitter: number, life: number)
	local segs = math.max(3, math.floor((b - a).Magnitude / math.max(jitter * 2, 0.8)))
	segs = math.min(segs, if ctx.q >= 2 then 10 else 6)
	local prev = a
	for i = 1, segs do
		local t = i / segs
		local p = a:Lerp(b, t)
		if i < segs then
			p += randDir() * jitter
		end
		local seg = bar(ctx, prev, p, width, color, 0, life + 0.1)
		tween(seg, life, { Transparency = 1 })
		prev = p
	end
end
Blocks.lightning = bolt

--- Stachel aus zwei Keilen (Rücken an Rücken), Spitze nach oben bzw. entlang `up`.
local function spike(ctx: any, base: Vector3, up: Vector3, height: number, width: number, color: Color3, material: Enum.Material?, life: number?): { BasePart }
	local look = CFrame.lookAt(base, base + up) * CFrame.Angles(-PI * 0.5, 0, 0)
	local spin = CFrame.Angles(0, rand() * TWO_PI, 0)
	local out = {}
	for side = -1, 1, 2 do
		local w = part(ctx, {
			Class = "WedgePart",
			Size = V3(width, height, width * 0.5),
			-- Keil: senkrechte Fläche hinten (+Z). Beide senkrechten Flächen zur Mitte drehen = Grat oben.
			CFrame = look * spin * CF(0, height * 0.5, side * width * 0.25) * CFrame.Angles(0, if side > 0 then PI else 0, 0),
			Color = color,
			Material = material or Enum.Material.Slate,
			Life = life,
		})
		table.insert(out, w)
	end
	return out
end

--- Sichel (Halbmond) aus Neon-Stücken auf einem Kreisbogen.
local function crescent(ctx: any, cf: CFrame, radius: number, thick: number, color: Color3, arc: number?, life: number?): { BasePart }
	local n = if ctx.q >= 2 then 9 elseif ctx.q >= 1 then 7 else 5
	local span = arc or PI * 0.9
	local out = {}
	for i = 0, n - 1 do
		local t = i / (n - 1)
		local a = -span * 0.5 + span * t
		local w = thick * (0.35 + 0.65 * math.sin(PI * t))
		local p0 = cf * V3(math.cos(a) * radius, math.sin(a) * radius, 0)
		local a2 = a + span / (n - 1)
		local p1 = cf * V3(math.cos(a2) * radius, math.sin(a2) * radius, 0)
		if i < n - 1 then
			table.insert(out, bar(ctx, p0, p1, w, color, 0.05, life))
		end
	end
	return out
end

local function fadeAll(list: { BasePart }, seconds: number, extra: { [string]: any }?)
	for _, p in list do
		local goal: { [string]: any } = { Transparency = 1 }
		if extra then
			for k, v in extra do
				goal[k] = v
			end
		end
		tween(p, seconds, goal)
	end
end

-------------------------------------------------------------------------------- Bildschirm (nur Teilnehmer)
local screenGui: ScreenGui? = nil
local function overlay(): ScreenGui?
	if screenGui ~= nil and screenGui.Parent ~= nil then
		return screenGui
	end
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if pg == nil then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AttackFxScreen"
	gui.IgnoreGuiInset = true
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
	local home = ctx.home()
	local r = ctx.reach * 0.9
	local ring, ringStrokes = hoop(ctx, CF(home + V3(0, 0.15, 0)), r * 2.2, ctx.c1, 0.06, 0.1, ctx.dur + 1)
	local dome = part(ctx, {
		Shape = Enum.PartType.Ball,
		Size = V3(r * 1.6, ctx.height * 1.25, r * 1.6),
		CFrame = CF(home + V3(0, ctx.height * 0.5, 0)),
		Color = ctx.c1,
		Material = Enum.Material.ForceField,
		Transparency = 0.15,
		Life = ctx.dur + 1,
	})
	local t0 = 0
	local nextArc = 0
	ctx.step(function(dt: number, t: number)
		t0 = t
		local pulse = 1 + 0.12 * math.sin(t * 14)
		ring.Size = V3(r * 2.2 * pulse, 0.05, r * 2.2 * pulse)
		if t >= nextArc and ctx.q >= 1 then
			nextArc = t + 0.09
			local base = home + V3((rand() - 0.5) * r * 1.4, rand() * ctx.height, (rand() - 0.5) * r * 1.4)
			bolt(ctx, base, base + randDir(0.6) * 2.2 * s, ctx.c2, 0.12 * s, 0.5 * s, 0.12)
		end
		return t < ctx.dur
	end)
	if ctx.q >= 1 then
		local holder, att = anchorAt(ctx, home + V3(0, ctx.height * 0.3, 0), ctx.dur + 2)
		local e = emitter(att, {
			Texture = TEX.spark,
			Color = cs(ctx.c1, WHITE),
			Size = ns(0.5 * s, 0),
			Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(4 * s, 8 * s),
			SpreadAngle = Vector2.new(30, 30),
			Acceleration = V3(0, 6 * s, 0),
			Rate = ctx.n(30),
			Enabled = true,
		})
		e.EmissionDirection = Enum.NormalId.Top
		ctx.later(ctx.dur, function()
			e.Enabled = false
		end)
		Debris:AddItem(holder, ctx.dur + 2)
	end
	ctx.later(ctx.dur, function()
		fadeAll({ dome }, 0.25)
		growHoop(ring, ringStrokes, 0.25, r * 3)
	end)
	return t0
end

-- charge-shot: Teilchen fliegen zur Quelle, eine Kugel wächst dort (folgt dem Maul/der Pranke).
function Blocks.orb(ctx: any)
	local s = ctx.s
	local core = ball(ctx, ctx.src(), 0.2, WHITE, 0, ctx.dur + 1)
	local shell = ball(ctx, ctx.src(), 0.3, ctx.c1, 0.35, ctx.dur + 1)
	local nextMote = 0
	ctx.step(function(_dt: number, t: number)
		local k = math.clamp(t / math.max(ctx.dur, 0.05), 0, 1)
		local d = (0.3 + 2.2 * k) * s
		local p = ctx.src()
		core.Size = V3(d * 0.55, d * 0.55, d * 0.55)
		core.CFrame = CF(p)
		shell.Size = V3(d, d, d)
		shell.CFrame = CF(p)
		if t >= nextMote then
			nextMote = t + (if ctx.q >= 2 then 0.03 else 0.07)
			local from = p + randDir() * (3 + rand() * 2) * s
			local mote = bar(ctx, from, from + (p - from).Unit * 0.6 * s, 0.12 * s, ctx.c1, 0, 0.5)
			tween(mote, 0.22, { CFrame = CFrame.lookAt(p, p + (p - from).Unit), Transparency = 0.6 })
		end
		return t < ctx.dur
	end)
	ctx.later(ctx.dur, function()
		fadeAll({ core, shell }, 0.12)
	end)
end

-- awakening-burst (Anfang): Lichtstreifen werden von allen Seiten in einen Punkt gesaugt.
function Blocks.suck(ctx: any)
	local s = ctx.s
	local nextStreak = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextStreak then
			nextStreak = t + (if ctx.q >= 2 then 0.025 else 0.06)
			local c = ctx.src()
			local from = c + randDir() * (5 + rand() * 3) * s
			local streak = bar(ctx, from, from + (c - from).Unit * 1.6 * s, 0.1 * s, if rand() < 0.5 then ctx.c1 else WHITE, 0, 0.6)
			tween(streak, 0.28, { CFrame = CFrame.lookAt(c, c + (c - from).Unit), Size = V3(0.05, 0.05, 0.3), Transparency = 0.5 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		return t < ctx.dur
	end)
	if ctx.q >= 1 then
		local glow = ball(ctx, ctx.src(), 0.5 * s, WHITE, 0.1, ctx.dur + 1)
		ctx.step(function(_dt: number, t: number)
			local k = math.clamp(t / math.max(ctx.dur, 0.05), 0, 1)
			glow.CFrame = CF(ctx.src())
			glow.Size = V3(1, 1, 1) * (0.4 + 1.4 * k) * s
			return t < ctx.dur
		end)
		ctx.later(ctx.dur, function()
			tween(glow, 0.1, { Transparency = 1 })
		end)
	end
end

-- arcane-missiles (Abschuss-Siegel): zwei Ringe drehen sich vor der Quelle, kleine Rauten kreisen.
function Blocks.sigil(ctx: any)
	local s = ctx.s
	local r1, st1 = hoop(ctx, CF(ctx.src()), 2.2 * s, ctx.c1, 0.07, 0, ctx.dur + 1)
	local r2, st2 = hoop(ctx, CF(ctx.src()), 3.2 * s, ctx.c2, 0.05, 0.15, ctx.dur + 1)
	local gems = {}
	for i = 1, ctx.n(4) do
		table.insert(gems, part(ctx, { Size = V3(0.35, 0.35, 0.35) * s, Color = WHITE, Life = ctx.dur + 1, CFrame = CF(ctx.src()) }))
	end
	ctx.step(function(_dt: number, t: number)
		local p = ctx.src()
		local face = facing(p + ctx.dir * 1.2 * s, ctx.dir)
		r1.CFrame = face * CFrame.Angles(0.35 * math.sin(t * 5), t * 6, 0)
		r2.CFrame = face * CFrame.Angles(0, -t * 4, 0.35 * math.sin(t * 4))
		for i, g in gems do
			local a = t * 5 + i * TWO_PI / #gems
			g.CFrame = CFrame.lookAt(p, p + ctx.dir) * CF(math.cos(a) * 1.8 * s, math.sin(a) * 1.8 * s, 0) * CFrame.Angles(t * 8, t * 5, 0)
		end
		return t < ctx.dur
	end)
	ctx.later(ctx.dur, function()
		growHoop(r1, st1, 0.2, 3 * s)
		growHoop(r2, st2, 0.2, 4.2 * s)
		fadeAll(gems, 0.2)
	end)
end

-- hyperspace-jump: Sternstreifen schiessen radial vom Angreifer weg (Sprint, Sprung, Teleport).
function Blocks.warp(ctx: any)
	local s = ctx.s
	local nextLine = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextLine then
			nextLine = t + (if ctx.q >= 2 then 0.02 else 0.05)
			local c = ctx.home() + V3(0, ctx.height * 0.5, 0)
			local d = randDir()
			local a = c + d * (1.5 + rand() * 2) * s
			local line = bar(ctx, a, a + d * 1.8 * s, 0.08 * s, if rand() < 0.3 then ctx.c1 else WHITE, 0.1, 0.5)
			tween(line, 0.3, { CFrame = line.CFrame + d * 7 * s, Transparency = 1 })
		end
		return t < ctx.dur
	end)
end

-- railgun (Aufladen): Punkt an der Quelle, aus dem immer schnellere Ringe pulsen.
function Blocks.rail(ctx: any)
	local s = ctx.s
	local dot = ball(ctx, ctx.src(), 0.5 * s, WHITE, 0, ctx.dur + 1)
	local nextRing = 0
	ctx.step(function(_dt: number, t: number)
		local p = ctx.src()
		dot.CFrame = CF(p)
		if t >= nextRing then
			local k = math.clamp(t / math.max(ctx.dur, 0.05), 0, 1)
			nextRing = t + 0.25 - 0.17 * k
			local ring, st = hoop(ctx, facing(p, ctx.dir), 0.6 * s, ctx.c1, 0.1, 0.05, 0.6)
			growHoop(ring, st, 0.35, 3.5 * s)
		end
		return t < ctx.dur
	end)
	ctx.later(ctx.dur, function()
		tween(dot, 0.1, { Transparency = 1 })
	end)
end

-- Glut: Funken und Flammen steigen um den Angreifer auf (Feuer-Dinos, Segel).
function Blocks.embers(ctx: any)
	local s = ctx.s
	local holder = anchorAt(ctx, ctx.home() + V3(0, ctx.height * 0.35, 0), ctx.dur + 2)
	-- Box-Form: der Emitter hängt direkt am Teil (dessen Grösse bestimmt die Fläche)
	local e = emitter(holder, {
		Texture = TEX.fire,
		Color = cs(ctx.c1, ctx.c2),
		Size = ns(1.4 * s, 0),
		Transparency = ns(0.2, 1),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(2 * s, 5 * s),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = V3(0, 8 * s, 0),
		Rate = ctx.n(40),
		Enabled = true,
	})
	e.Shape = Enum.ParticleEmitterShape.Box
	holder.Size = V3(ctx.reach, ctx.height * 0.6, ctx.reach)
	ctx.later(ctx.dur, function()
		e.Enabled = false
	end)
	lightAt(ctx, ctx.home() + V3(0, ctx.height * 0.5, 0), ctx.c1, 18 * s, ctx.dur + 0.2, 2)
end

-- frost-nova (Anfang): Frostnebel am Boden, Eiskristalle wachsen um den Angreifer.
function Blocks.frost(ctx: any)
	local s = ctx.s
	local home = ctx.home()
	local shards = {}
	local count = ctx.n(8)
	for i = 1, count do
		local a = i * TWO_PI / count
		local base = home + V3(math.cos(a), 0, math.sin(a)) * ctx.reach * 0.9
		ctx.later((i / count) * ctx.dur * 0.7, function()
			for _, p in spike(ctx, base, V3(math.cos(a) * 0.3, 1, math.sin(a) * 0.3), (1.2 + rand()) * s, 0.5 * s, ctx.c1, Enum.Material.Glass, ctx.dur + 1) do
				p.Transparency = 0.25
				table.insert(shards, p)
			end
		end)
	end
	if ctx.q >= 1 then
		puff(ctx, home + V3(0, 0.5, 0), 25, {
			Texture = TEX.smoke,
			Color = cs(ctx.c2),
			Size = ns(2.5 * s, 4 * s),
			Transparency = ns(0.4, 1),
			Lifetime = NumberRange.new(0.8, 1.2),
			Speed = NumberRange.new(2 * s, 4 * s),
			SpreadAngle = Vector2.new(180, 10),
			LightEmission = 0.3,
		})
	end
	ctx.later(ctx.dur, function()
		fadeAll(shards, 0.3)
	end)
end

-- Gewitter: Blitze schlagen von oben in den Angreifer (lädt ihn auf).
function Blocks.storm(ctx: any)
	local s = ctx.s
	local nextBolt = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextBolt then
			nextBolt = t + 0.22
			local top = ctx.home() + V3((rand() - 0.5) * 6 * s, ctx.height + 14 * s, (rand() - 0.5) * 6 * s)
			bolt(ctx, top, ctx.home() + V3(0, ctx.height * 0.7, 0), ctx.c1, 0.2 * s, 1.2 * s, 0.15)
			lightAt(ctx, top, ctx.c1, 20, 0.15, 3)
		end
		return t < ctx.dur
	end)
end

-- Brüll-Wellen: Schallringe laufen vom Maul nach vorn.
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
		end
		return t < ctx.dur
	end)
end

-------------------------------------------------------------------------------- TRAVEL (Strahl, Geschoss)

-- energy-beam, red-laser-beam, void-beam, water-stream-beam, railgun (Schuss): Strahl Quelle -> Ziel.
-- style: "energy" (weisser Kern, Farbrand, Flammenfunken), "laser" (schmal, hell), "void" (Rauchkern + Doppelspirale),
-- "water" (Blasen + Streifen), "rail" (Kopf-Blase vorne, danach Wellenrest).
function Blocks.beam(ctx: any, style: string?)
	local s = ctx.s
	local kind = style or "energy"
	local hold = 0.42 + (if ctx.tier >= 4 then 0.25 else 0)
	local srcP, a0 = anchorAt(ctx, ctx.src(), hold + 2)
	local dstP, a1 = anchorAt(ctx, ctx.tgt(), hold + 2)
	local beams = {}
	local function mk(width: number, color: Color3, light: number, curve: number?): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0 = 0
		b.Width1 = 0
		b.Color = cs(color)
		b.LightEmission = light
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 20
		b.Transparency = ns(0, 0)
		b.CurveSize0 = curve or 0
		b.CurveSize1 = -(curve or 0)
		b.Parent = srcP
		table.insert(beams, { beam = b, width = width })
		return b
	end
	local w = 1.4 * s
	if kind == "laser" then
		mk(w * 0.35, WHITE, 1)
		mk(w * 0.9, ctx.c1, 1)
	elseif kind == "void" then
		mk(w * 1.2, ctx.c1, 0.4)
		mk(w * 0.25, WHITE, 1, 3 * s)
		mk(w * 0.25, ctx.c2, 1, -3 * s)
	elseif kind == "water" then
		mk(w * 1.1, ctx.c1, 0.6)
		mk(w * 0.3, WHITE, 1, 0.6 * s)
		mk(w * 0.3, WHITE, 1, -0.6 * s)
	elseif kind == "rail" then
		mk(w * 0.5, WHITE, 1)
		mk(w * 1.0, ctx.c1, 1)
	else
		mk(w * 0.45, WHITE, 1)
		mk(w * 1.3, ctx.c1, 1)
		mk(w * 1.9, ctx.c2, 0.6)
	end
	local head: BasePart? = nil
	if kind == "rail" then
		head = ball(ctx, ctx.src(), 2.4 * s, WHITE, 0, hold + 1)
	end
	local edge: ParticleEmitter? = nil
	local edgeHolder: BasePart? = nil
	if ctx.q >= 1 and kind ~= "laser" then
		edgeHolder = anchorAt(ctx, ctx.src(), hold + 2)
		edge = emitter(edgeHolder :: BasePart, {
			Texture = if kind == "water" then TEX.smoke else TEX.spark,
			Color = cs(ctx.c1, WHITE),
			Size = ns(0.8 * s, 0),
			Lifetime = NumberRange.new(0.25, 0.5),
			Speed = NumberRange.new(2 * s, 5 * s),
			SpreadAngle = Vector2.new(180, 180),
			Rate = ctx.n(70),
			Enabled = true,
		})
		edge.Shape = Enum.ParticleEmitterShape.Box
	end
	ctx.step(function(_dt: number, t: number)
		local a = ctx.src()
		local b = ctx.tgt()
		srcP.CFrame = CF(a)
		dstP.CFrame = CF(b)
		local grow = math.clamp(t / 0.12, 0, 1)
		local fade = 1 - math.clamp((t - hold) / 0.2, 0, 1)
		local wob = 1 + 0.12 * math.sin(t * 40)
		for i, e in beams do
			local width = e.width * grow * fade * wob
			e.beam.Width0 = width
			e.beam.Width1 = width * 0.85
			if kind == "void" and i > 1 then
				local c = 3 * s * math.sin(t * 18 + i * PI)
				e.beam.CurveSize0 = c
				e.beam.CurveSize1 = -c
			end
		end
		if head then
			local k = math.clamp(t / 0.15, 0, 1)
			head.CFrame = CF(a:Lerp(b, k))
			head.Transparency = if k >= 1 then 1 else 0
		end
		if edgeHolder then
			local d = b - a
			edgeHolder.Size = V3(w, w, math.max(d.Magnitude, 0.2))
			edgeHolder.CFrame = CFrame.lookAt((a + b) * 0.5, b)
		end
		return t < hold + 0.2
	end)
	ctx.later(hold, function()
		if edge then
			edge.Enabled = false
		end
		if kind == "rail" and ctx.q >= 1 then
			-- Wellenrest wie im railgun-GIF
			local a, b = ctx.src(), ctx.tgt()
			for i = 1, 6 do
				local p = a:Lerp(b, i / 7) + randDir() * 0.4 * s
				local blip = ball(ctx, p, 0.5 * s, ctx.c1, 0.2, 1)
				tween(blip, 0.4, { Transparency = 1, Size = V3(0.1, 0.1, 0.1) })
			end
		end
	end)
	lightAt(ctx, ctx.src(), ctx.c1, 20 * s, hold, 3)
end

--- Flug eines Geschosses auf einer Bahn (Bezier), ruft onHit am Ende.
local function fly(ctx: any, obj: BasePart, from: Vector3, ctrl: Vector3, toFn: () -> Vector3, seconds: number, onHit: (() -> ())?)
	ctx.step(function(_dt: number, t: number)
		local k = math.clamp(t / seconds, 0, 1)
		local to = toFn()
		local p = (1 - k) ^ 2 * from + 2 * (1 - k) * k * ctrl + k ^ 2 * to
		local ahead = (1 - k) * ctrl + k * to - p
		obj.CFrame = if ahead.Magnitude > 1e-3 then CFrame.lookAt(p, p + ahead) else CF(p)
		if k >= 1 then
			obj.Transparency = 1
			if onHit then
				onHit()
			end
			return false
		end
		return true
	end)
end

local function trailOn(p: BasePart, color: Color3, width: number, life: number)
	local a0 = Instance.new("Attachment")
	a0.Position = V3(0, width * 0.5, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = V3(0, -width * 0.5, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = life
	tr.LightEmission = 1
	tr.Color = cs(color, WHITE)
	tr.Transparency = ns(0, 1)
	tr.FaceCamera = true
	tr.Parent = p
end

-- fireball: glühende Kugel mit Schweif fliegt im Bogen auf das Ziel (Einschlag kommt vom Ziel-Baustein).
function Blocks.comet(ctx: any)
	local s = ctx.s
	local from = ctx.src()
	local d = 1.6 * s
	local c = ball(ctx, from, d, ctx.c1, 0, ctx.dur + 1)
	trailOn(c, ctx.c1, d * 0.8, 0.35)
	if ctx.q >= 1 then
		local _, att = anchorAt(ctx, from, ctx.dur + 1)
		att.Parent = c
		local e = emitter(att, {
			Texture = TEX.fire,
			Color = cs(ctx.c1, ctx.c2),
			Size = ns(d, 0),
			Lifetime = NumberRange.new(0.2, 0.35),
			Speed = NumberRange.new(0.5, 1),
			Rate = ctx.n(60),
			Enabled = true,
		})
		e.LightEmission = 1
	end
	local mid = (from + ctx.tgt()) * 0.5 + V3(0, 6 * s, 0)
	fly(ctx, c, from, mid, ctx.tgt, ctx.dur)
end

-- arcane-missiles: mehrere Lenkgeschosse auf gebogenen Bahnen, versetzt gestartet.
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
			local m = ball(ctx, from, 0.7 * s, if i % 2 == 0 then ctx.c2 else ctx.c1, 0, flight + 1)
			trailOn(m, ctx.c1, 0.6 * s, 0.3)
			fly(ctx, m, from, (from + ctx.tgt()) * 0.5 + bend, ctx.tgt, flight - (i - 1) * 0.03)
		end)
	end
end

-- charge-shot (Schuss): länglicher Bolzen mit Ringen fliegt gerade.
function Blocks.bolt(ctx: any)
	local s = ctx.s
	local from = ctx.src()
	local core = part(ctx, { Shape = Enum.PartType.Ball, Size = V3(1.1, 1.1, 2.6) * s, CFrame = CF(from), Color = WHITE, Life = ctx.dur + 1 })
	local glow = part(ctx, { Shape = Enum.PartType.Ball, Size = V3(1.8, 1.8, 3.4) * s, CFrame = CF(from), Color = ctx.c1, Transparency = 0.4, Life = ctx.dur + 1 })
	trailOn(core, ctx.c1, 1 * s, 0.25)
	local rings = {}
	for i = 1, ctx.n(3) do
		local hp, hs = hoop(ctx, CF(from), 2.4 * s, ctx.c1, 0.08, 0.1, ctx.dur + 1)
		table.insert(rings, { part = hp, strokes = hs })
	end
	ctx.step(function(_dt: number, t: number)
		local k = math.clamp(t / ctx.dur, 0, 1)
		local a, b = ctx.src(), ctx.tgt()
		local p = a:Lerp(b, k)
		local look = CFrame.lookAt(p, b)
		core.CFrame = look
		glow.CFrame = look
		for i, r in rings do
			r.part.CFrame = look * CF(0, 0, i * 1.2 * s) * CFrame.Angles(-PI * 0.5, 0, 0)
		end
		if k >= 1 then
			fadeAll({ core, glow }, 0.05)
			for _, r in rings do
				growHoop(r.part, r.strokes, 0.12, 3.5 * s)
			end
			return false
		end
		return true
	end)
end

-- wind-blade-volley: Sichelklingen fliegen nacheinander, Blätter wirbeln mit.
function Blocks.blades(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 3), 1, 6)
	n = math.max(1, ctx.n(n))
	local flight = math.max(ctx.dur - 0.07 * (n - 1), 0.15)
	for i = 1, n do
		ctx.later((i - 1) * 0.07, function()
			local from = ctx.src() + V3(0, (i - (n + 1) * 0.5) * 0.6 * s, 0)
			local holder = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(from), Transparency = 1, Life = flight + 1 })
			local blade = crescent(ctx, CF(from), 1.6 * s, 0.45 * s, ctx.c1, nil, flight + 1)
			local offsets = {}
			for _, b in blade do
				table.insert(offsets, holder.CFrame:ToObjectSpace(b.CFrame))
			end
			ctx.step(function(_dt: number, t: number)
				local k = math.clamp(t / flight, 0, 1)
				local p = from:Lerp(ctx.tgt(), k)
				local cf = CFrame.lookAt(p, ctx.tgt()) * CFrame.Angles(0, PI * 0.5, 0) * CFrame.Angles(0, 0, t * 4)
				for j, b in blade do
					b.CFrame = cf * offsets[j]
				end
				if k >= 1 then
					fadeAll(blade, 0.08)
					return false
				end
				return true
			end)
		end)
	end
	if ctx.q >= 1 then
		puff(ctx, ctx.src(), 12, {
			Color = cs(ctx.c2),
			Size = ns(0.4 * s, 0.1),
			Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(6 * s, 12 * s),
			SpreadAngle = Vector2.new(40, 40),
			LightEmission = 0.4,
			RotSpeed = NumberRange.new(-200, 200),
		})
	end
end

-- sniper-tracer: Mündungsblitz an der Quelle, dünne Leuchtspur, Einschlagwölkchen.
function Blocks.tracer(ctx: any)
	local s = ctx.s
	ctx.later(math.max(ctx.dur - 0.06, 0), function()
		local a, b = ctx.src(), ctx.tgt()
		local flash = ball(ctx, a, 1.6 * s, WHITE, 0, 0.5)
		tween(flash, 0.12, { Transparency = 1, Size = V3(0.3, 0.3, 0.3) })
		local line = bar(ctx, a, b, 0.12 * s, ctx.c1, 0, 0.6)
		tween(line, 0.2, { Transparency = 1, Size = V3(0.02, 0.02, line.Size.Z) })
	end)
end

-- earth-spikes: glühende Linie am Boden, Stacheln brechen nacheinander bis zum Ziel hervor.
function Blocks.spikes(ctx: any)
	local s = ctx.s
	local a, b = ctx.home(), ctx.ground()
	local dir = flatDir(a, b)
	local dist = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
	local count = math.clamp(math.floor(dist / (2.2 * s)), 3, ctx.n(12))
	local glow = bar(ctx, a + V3(0, 0.1, 0), b + V3(0, 0.1, 0), 0.35 * s, ctx.c2, 0.1, ctx.dur + 1.2)
	tween(glow, ctx.dur + 0.5, { Transparency = 1 })
	for i = 1, count do
		local k = i / count
		ctx.later(ctx.dur * k * 0.95, function()
			local base = a + dir * dist * k + dir:Cross(Vector3.yAxis) * (rand() - 0.5) * 1.2 * s
			local h = (1.5 + 2.5 * k + rand()) * s
			local list = spike(ctx, base - V3(0, h, 0), V3((rand() - 0.5) * 0.3, 1, (rand() - 0.5) * 0.3), h, 0.9 * s, ctx.c1, Enum.Material.Slate, 2.5)
			for _, p in list do
				tween(p, 0.12, { CFrame = p.CFrame + V3(0, h, 0) }, Enum.EasingStyle.Back)
				ctx.later(0.7 + 0.3 * k, function()
					tween(p, 0.35, { CFrame = p.CFrame - V3(0, h, 0), Transparency = 1 })
				end)
			end
			if ctx.q >= 1 then
				puff(ctx, base, 6, {
					Texture = TEX.smoke,
					Color = cs(ctx.c1),
					Size = ns(0.8 * s, 1.6 * s),
					Transparency = ns(0.3, 1),
					Lifetime = NumberRange.new(0.4, 0.7),
					Speed = NumberRange.new(3 * s, 6 * s),
					SpreadAngle = Vector2.new(50, 50),
					LightEmission = 0,
				})
			end
		end)
	end
end

-- earthsplitter-cleave: glühender Riss im Boden läuft zum Ziel, Brocken springen hoch.
function Blocks.crack(ctx: any)
	local s = ctx.s
	local a, b = ctx.home(), ctx.ground()
	local dir = flatDir(a, b)
	local side = dir:Cross(Vector3.yAxis)
	local dist = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
	local n = math.clamp(math.floor(dist / (1.8 * s)), 4, if ctx.q >= 2 then 14 else 8)
	local prev = a + V3(0, 0.12, 0)
	for i = 1, n do
		local k = i / n
		ctx.later(ctx.dur * k * 0.9, function()
			local p = a + dir * dist * k + side * (rand() - 0.5) * 1.4 * s + V3(0, 0.12, 0)
			local seg = bar(ctx, prev, p, 0.45 * s, ctx.c1, 0, 2)
			seg.Size = V3(0.6 * s, 0.15, seg.Size.Z)
			tween(seg, 1.4, { Color = Color3.fromRGB(60, 30, 20), Transparency = 0.6 })
			ctx.later(1.4, function()
				tween(seg, 0.3, { Transparency = 1 })
			end)
			prev = p
			if ctx.q >= 1 and i % 2 == 0 then
				local rock = part(ctx, { Size = V3(0.7, 0.6, 0.8) * s, CFrame = CF(p), Color = Color3.fromRGB(90, 75, 65), Material = Enum.Material.Slate, Life = 1.2 })
				tween(rock, 0.45, { CFrame = CF(p + V3(0, 3 * s, 0) + side * (rand() - 0.5) * 2 * s) * CFrame.Angles(rand() * 3, rand() * 3, 0), Transparency = 1 })
			end
		end)
	end
end

-- Wasserwelle: eine Wand aus Wasser rollt am Boden zum Ziel.
function Blocks.wave(ctx: any)
	local s = ctx.s
	local a, b = ctx.home(), ctx.ground()
	local dir = flatDir(a, b)
	local wall = part(ctx, {
		Size = V3(6 * s, 3 * s, 1.5 * s),
		CFrame = CFrame.lookAt(a + V3(0, 1.5 * s, 0), a + V3(0, 1.5 * s, 0) + dir),
		Color = ctx.c1,
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		Life = ctx.dur + 1,
	})
	local foam = part(ctx, { Size = V3(6.2 * s, 0.5 * s, 1.7 * s), CFrame = wall.CFrame * CF(0, 1.6 * s, 0), Color = WHITE, Transparency = 0.1, Life = ctx.dur + 1 })
	ctx.step(function(_dt: number, t: number)
		local k = math.clamp(t / ctx.dur, 0, 1)
		local p = a:Lerp(ctx.ground(), k) + V3(0, (1.5 + 1.2 * math.sin(k * PI)) * s, 0)
		local cf = CFrame.lookAt(p, p + dir)
		wall.CFrame = cf
		wall.Size = V3(6 * s, (3 + 2 * math.sin(k * PI)) * s, 1.5 * s)
		foam.CFrame = cf * CF(0, wall.Size.Y * 0.5 + 0.2, 0)
		if k >= 1 then
			fadeAll({ wall, foam }, 0.1)
			return false
		end
		return true
	end)
end

-- Meteor: brennender Fels fällt vom Himmel auf das Ziel (wie die Sieges-Variante, aber gezielt).
function Blocks.meteor(ctx: any)
	local s = ctx.s
	local target = ctx.ground()
	local from = target + V3(18 * s, 45 * s, -10 * s)
	local rock = ball(ctx, from, 4 * s, ctx.c1, 0, ctx.dur + 1)
	rock.Material = Enum.Material.Neon
	trailOn(rock, ctx.c1, 3 * s, 0.5)
	if ctx.q >= 1 then
		local _, att = anchorAt(ctx, from, ctx.dur + 1)
		att.Parent = rock
		emitter(att, {
			Texture = TEX.fire,
			Color = cs(ctx.c1, ctx.c2),
			Size = ns(5 * s, 0),
			Lifetime = NumberRange.new(0.3, 0.5),
			Speed = NumberRange.new(1, 3),
			Rate = ctx.n(50),
			Enabled = true,
		})
	end
	fly(ctx, rock, from, (from + target) * 0.5 + V3(0, 6 * s, 0), ctx.ground, ctx.dur)
end

-- Blitzkette: Zickzack-Blitze springen von der Quelle zum Ziel (dreimal flackernd).
function Blocks.chain(ctx: any)
	local s = ctx.s
	for i = 0, 2 do
		ctx.later(math.max(ctx.dur - 0.18 + i * 0.07, 0), function()
			bolt(ctx, ctx.src(), ctx.tgt(), if i == 1 then WHITE else ctx.c1, 0.25 * s, 1.1 * s, 0.14)
		end)
	end
	ctx.later(math.max(ctx.dur - 0.18, 0), function()
		lightAt(ctx, ctx.tgt(), ctx.c1, 25 * s, 0.3, 5)
	end)
end

-- Atem: Kegel aus Feuer, Frost oder Gift strömt aus dem Maul auf das Ziel.
function Blocks.breath(ctx: any, kind: string?)
	local s = ctx.s
	local holder, att = anchorAt(ctx, ctx.src(), ctx.dur + 1.5)
	local tex = if kind == "frost" or kind == "poison" then TEX.smoke else TEX.fire
	local e = emitter(att, {
		Texture = tex,
		Color = cs(ctx.c1, ctx.c2),
		Size = ns(1.2 * s, 4 * s),
		Transparency = ns(0.1, 1),
		Lifetime = NumberRange.new(0.35, 0.5),
		Speed = NumberRange.new(28 * s, 36 * s),
		SpreadAngle = Vector2.new(12, 12),
		Rate = ctx.n(120),
		LightEmission = if kind == "poison" then 0.5 else 1,
	})
	e.EmissionDirection = Enum.NormalId.Front
	local start = math.max(ctx.dur - 0.45, 0)
	ctx.step(function(_dt: number, t: number)
		local p = ctx.src()
		holder.CFrame = CFrame.lookAt(p, ctx.tgt())
		e.Enabled = t >= start and t < ctx.dur + 0.25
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
		end)
	end
end

-- Doppelspirale (Hybride): zwei Kugeln in beiden Farben winden sich zum Ziel.
function Blocks.spiral(ctx: any)
	local s = ctx.s
	local balls = { ball(ctx, ctx.src(), 1.1 * s, ctx.c1, 0, ctx.dur + 1), ball(ctx, ctx.src(), 1.1 * s, ctx.c2, 0, ctx.dur + 1) }
	trailOn(balls[1], ctx.c1, 0.9 * s, 0.4)
	trailOn(balls[2], ctx.c2, 0.9 * s, 0.4)
	ctx.step(function(_dt: number, t: number)
		local k = math.clamp(t / ctx.dur, 0, 1)
		local a, b = ctx.src(), ctx.tgt()
		local look = CFrame.lookAt(a:Lerp(b, k), b)
		local r = 2 * s * (1 - k * 0.8)
		for i, bl in balls do
			local ang = t * 16 + i * PI
			bl.CFrame = look * CF(math.cos(ang) * r, math.sin(ang) * r, 0)
		end
		if k >= 1 then
			fadeAll(balls, 0.05)
			return false
		end
		return true
	end)
end

-------------------------------------------------------------------------------- IMPACT (am Ziel)

-- anime-impact-frame: ein Bild lang schwarzer Rahmen mit weissen Speedlines (nur Teilnehmer), dann Stern.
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
			for i = 1, lines do
				local f = Instance.new("Frame")
				f.AnchorPoint = Vector2.new(0, 0.5)
				f.Position = UDim2.fromScale(0.5, 0.5)
				f.Size = UDim2.new(0.7, 0, 0, 2 + rand(0, 3))
				f.Rotation = i * 360 / lines + rand(-4, 4)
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
			Debris:AddItem(root, 0.12)
		end
	end
	Blocks.star(ctx)
end

-- anime-impact-frame (Stern) / awakening-burst (gross): stachliger Leuchtstern am Ziel (Billboard).
function Blocks.star(ctx: any, big: string?)
	local s = ctx.s * (if big == "big" then 2.2 else 1)
	local holder = part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(ctx.tgt()), Transparency = 1, Life = 1 })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(7 * s, 7 * s)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Adornee = holder
	gui.Parent = holder
	local spikes = if ctx.q >= 1 then 16 else 10
	for i = 1, spikes do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		local long = if i % 2 == 0 then 0.95 else 0.7
		f.Size = UDim2.fromScale(long, 0.07)
		f.Rotation = i * 360 / spikes
		f.BackgroundColor3 = ctx.c1
		f.BorderSizePixel = 0
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = gui
	end
	local core = Instance.new("Frame")
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromScale(0.38, 0.38)
	core.BackgroundColor3 = WHITE
	core.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = core
	core.Parent = gui
	gui.Size = UDim2.fromScale(1 * s, 1 * s)
	tween(gui, 0.1, { Size = UDim2.fromScale(7 * s, 7 * s) }, Enum.EasingStyle.Back)
	ctx.later(0.16, function()
		for _, f in gui:GetChildren() do
			if f:IsA("Frame") then
				tween(f, 0.22, { BackgroundTransparency = 1 })
			end
		end
	end)
end

-- Schockring am Boden (und senkrecht).
function Blocks.ring(ctx: any, big: string?)
	local s = ctx.s * (if big == "big" then 3 else 1)
	local p = ctx.ground() + V3(0, 0.2, 0)
	local ring, st = hoop(ctx, CF(p), 2 * s, ctx.c1, 0.1, 0, 1.2)
	growHoop(ring, st, 0.5, 14 * s)
	if big ~= "big" or ctx.q >= 1 then
		local up, ust = hoop(ctx, facing(ctx.tgt(), ctx.dir), 1.5 * s, WHITE, 0.1, 0.1, 1)
		growHoop(up, ust, 0.35, 9 * s)
	end
end

-- ground-slam: weisse Fontäne, Staubwolken und Kiesel am Boden.
function Blocks.dust(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local spout = part(ctx, { Size = V3(1.2, 0.2, 1.2) * s, CFrame = CF(p), Color = Color3.fromRGB(255, 245, 220), Life = 1 })
	tween(spout, 0.15, { Size = V3(1.6 * s, 5 * s, 1.6 * s), CFrame = CF(p + V3(0, 2.5 * s, 0)) })
	ctx.later(0.15, function()
		tween(spout, 0.2, { Transparency = 1, Size = V3(0.2, 6 * s, 0.2) })
	end)
	local flat, fst = hoop(ctx, CF(p + V3(0, 0.1, 0)), 2 * s, Color3.fromRGB(255, 240, 210), 0.14, 0.1, 1)
	growHoop(flat, fst, 0.3, 9 * s)
	puff(ctx, p + V3(0, 0.5, 0), 18, {
		Texture = TEX.smoke,
		Color = cs(Color3.fromRGB(150, 130, 110)),
		Size = ns(1.5 * s, 3.5 * s),
		Transparency = ns(0.2, 1),
		Lifetime = NumberRange.new(0.7, 1.2),
		Speed = NumberRange.new(4 * s, 9 * s),
		SpreadAngle = Vector2.new(85, 15),
		LightEmission = 0,
		Drag = 3,
	})
	if ctx.q >= 1 then
		for _ = 1, ctx.n(8) do
			local pebble = part(ctx, { Size = V3(0.4, 0.4, 0.4) * s, CFrame = CF(p + V3(0, 0.5, 0)), Color = Color3.fromRGB(110, 95, 80), Material = Enum.Material.Slate, Life = 1 })
			local d = randDir(0.8)
			tween(pebble, 0.6, { CFrame = CF(p + d * 5 * s), Transparency = 1 }, Enum.EasingStyle.Quad)
		end
	end
end

-- fireball (Explosion): Kuppel wächst, Funken spritzen, Rauch bleibt.
function Blocks.explosion(ctx: any)
	local s = ctx.s
	local p = ctx.tgt()
	local dome = ball(ctx, p, 1 * s, ctx.c1, 0, 1.4)
	tween(dome, 0.25, { Size = V3(9, 9, 9) * s, Transparency = 0.6 })
	ctx.later(0.25, function()
		tween(dome, 0.3, { Transparency = 1 })
	end)
	local core = ball(ctx, p, 1 * s, WHITE, 0, 1)
	tween(core, 0.18, { Size = V3(5, 5, 5) * s, Transparency = 1 })
	puff(ctx, p, 30, {
		Texture = TEX.fireSpark,
		Color = cs(ctx.c1, ctx.c2),
		Size = ns(0.6 * s, 0),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(12 * s, 24 * s),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, -20, 0),
	})
	if ctx.q >= 1 then
		puff(ctx, p, 12, {
			Texture = TEX.smoke,
			Color = cs(Color3.fromRGB(60, 50, 45)),
			Size = ns(3 * s, 6 * s),
			Transparency = ns(0.3, 1),
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(2 * s, 5 * s),
			SpreadAngle = Vector2.new(180, 180),
			LightEmission = 0,
		})
	end
	lightAt(ctx, p, ctx.c1, 30 * s, 0.6, 6)
end

-- frost-nova: Eisscheibe am Boden, Kristallkranz bricht um das Ziel hervor, Frostfunken.
function Blocks.nova(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local flash = ball(ctx, ctx.tgt(), 2 * s, WHITE, 0, 0.6)
	tween(flash, 0.15, { Size = V3(5, 5, 5) * s, Transparency = 1 })
	local plate = disc(ctx, p + V3(0, 0.12, 0), 1 * s, 0.2, ctx.c1, 0.15, 1.8)
	plate.Material = Enum.Material.Glass
	tween(plate, 0.25, { Size = V3(0.2, 10 * s, 10 * s) })
	ctx.later(1.1, function()
		tween(plate, 0.5, { Transparency = 1 })
	end)
	local count = ctx.n(12)
	local crystals = {}
	for i = 1, count do
		local a = i * TWO_PI / count
		local base = p + V3(math.cos(a), 0, math.sin(a)) * 4.6 * s
		for _, c in spike(ctx, base, V3(math.cos(a) * 0.35, 1, math.sin(a) * 0.35), (1.4 + rand() * 1.4) * s, 0.45 * s, ctx.c2, Enum.Material.Glass, 1.8) do
			c.Transparency = 0.2
			table.insert(crystals, c)
		end
	end
	ctx.later(0.9, function()
		fadeAll(crystals, 0.5)
	end)
	puff(ctx, ctx.tgt(), 20, {
		Color = cs(ctx.c2, WHITE),
		Size = ns(0.5 * s, 0),
		Lifetime = NumberRange.new(0.6, 1.1),
		Speed = NumberRange.new(5 * s, 10 * s),
		SpreadAngle = Vector2.new(180, 60),
	})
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
		local list = spike(ctx, base - V3(0, h, 0), V3(math.cos(a) * 0.4, 1, math.sin(a) * 0.4), h, 1 * s, ctx.c1, Enum.Material.Slate, 2)
		for _, sp in list do
			tween(sp, 0.1, { CFrame = sp.CFrame + V3(0, h, 0) }, Enum.EasingStyle.Back)
			ctx.later(0.8, function()
				tween(sp, 0.35, { CFrame = sp.CFrame - V3(0, h, 0), Transparency = 1 })
			end)
		end
	end
	Blocks.dust(ctx)
end

-- katana-combo: Sichel-Schnitte über dem Ziel (n Bögen in wechselnder Richtung).
function Blocks.slash(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 2), 1, 5)
	for i = 1, n do
		ctx.later((i - 1) * 0.07, function()
			local c = ctx.tgt()
			local cf = CFrame.lookAt(c, c - ctx.dir) * CFrame.Angles(0, 0, (i * 1.9) + rand() * 0.6)
			local arc = crescent(ctx, cf, 2.4 * s, 0.6 * s, if i % 2 == 0 then WHITE else ctx.c1, PI * 1.1, 0.8)
			fadeAll(arc, 0.25, nil)
		end)
	end
end

-- rapier-flurry: schnelle Stich-Linien und Funken am Ziel.
function Blocks.sparks(ctx: any, count: string?)
	local s = ctx.s
	local n = math.clamp(math.floor(tonumber(count) or 3), 1, 6)
	for i = 1, n do
		ctx.later((i - 1) * 0.05, function()
			local c = ctx.tgt() + randDir() * 1 * s
			local from = c - ctx.dir * 3 * s + randDir() * 0.6 * s
			local line = bar(ctx, from, c, 0.12 * s, ctx.c1, 0, 0.5)
			tween(line, 0.12, { Transparency = 1 })
			local star = ball(ctx, c, 0.8 * s, WHITE, 0, 0.4)
			tween(star, 0.12, { Transparency = 1, Size = V3(1.6, 1.6, 1.6) * s })
		end)
	end
	puff(ctx, ctx.tgt(), 14, {
		Texture = TEX.fireSpark,
		Color = cs(ctx.c1, WHITE),
		Size = ns(0.35 * s, 0),
		Lifetime = NumberRange.new(0.2, 0.45),
		Speed = NumberRange.new(8 * s, 16 * s),
		SpreadAngle = Vector2.new(70, 70),
	})
end

-- electrified: Blitzranken umzucken das Ziel eine Weile.
function Blocks.shock(ctx: any)
	local s = ctx.s
	local half = ctx.tgtHeight * 0.6
	local nextBolt = 0
	ctx.step(function(_dt: number, t: number)
		if t >= nextBolt then
			nextBolt = t + 0.07
			local c = ctx.tgt()
			local a = c + randDir() * half
			bolt(ctx, a, c + randDir() * half, if rand() < 0.4 then WHITE else ctx.c1, 0.12 * s, 0.6 * s, 0.1)
		end
		return t < 0.65
	end)
	lightAt(ctx, ctx.tgt(), ctx.c1, 18 * s, 0.6, 4)
end

-- awakening-burst (Höhepunkt): riesiger Stern, Lichtblitz und danach Flammen.
function Blocks.burst(ctx: any)
	Blocks.star(ctx, "big")
	local s = ctx.s
	local p = ctx.tgt()
	local orb = ball(ctx, p, 2 * s, WHITE, 0, 1)
	tween(orb, 0.2, { Size = V3(11, 11, 11) * s, Transparency = 1 })
	lightAt(ctx, p, ctx.c1, 40, 0.8, 8)
	Blocks.flames(ctx)
end

-- Wasserspritzer: Tropfen und Ring.
function Blocks.splash(ctx: any)
	local s = ctx.s
	local p = ctx.tgt()
	puff(ctx, p, 26, {
		Texture = TEX.spark,
		Color = cs(ctx.c1, WHITE),
		Size = ns(0.7 * s, 0.2 * s),
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(10 * s, 18 * s),
		SpreadAngle = Vector2.new(70, 70),
		Acceleration = V3(0, -40, 0),
		LightEmission = 0.3,
	})
	local ring, st = hoop(ctx, CF(ctx.ground() + V3(0, 0.1, 0)), 2 * s, ctx.c1, 0.1, 0.1, 1)
	growHoop(ring, st, 0.45, 10 * s)
end

-- Wassersäule: Geysir bricht unter dem Ziel hervor.
function Blocks.geyser(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local col = part(ctx, {
		Shape = Enum.PartType.Cylinder,
		Size = V3(1, 3 * s, 3 * s),
		CFrame = CF(p) * CFrame.Angles(0, 0, PI * 0.5),
		Color = ctx.c1,
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Life = 1.6,
	})
	local h = ctx.tgtHeight + 10 * s
	tween(col, 0.18, { Size = V3(h, 3.5 * s, 3.5 * s), CFrame = CF(p + V3(0, h * 0.5, 0)) * CFrame.Angles(0, 0, PI * 0.5) })
	ctx.later(0.45, function()
		tween(col, 0.4, { Transparency = 1, Size = V3(h, 0.5, 0.5) })
	end)
	Blocks.splash(ctx)
end

-- Bildschirmblitz in der Effekt-Farbe (nur Teilnehmer, unter der HUD).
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
	f.BackgroundTransparency = 0.6
	f.BorderSizePixel = 0
	f.Parent = gui
	tween(f, 0.35, { BackgroundTransparency = 1 })
	Debris:AddItem(f, 0.4)
end

function Blocks.light(ctx: any)
	lightAt(ctx, ctx.tgt(), ctx.c1, 26 * ctx.s, 0.5, 6)
end

-- Grosse Schockwelle über die halbe Arena (Stufe 4 und 5).
function Blocks.bigRing(ctx: any)
	Blocks.ring(ctx, "big")
end

-------------------------------------------------------------------------------- MINI (Normalangriff)

-- Biss-Spuren: zwei Zahnbögen schnappen am Ziel zu.
function Blocks.bite(ctx: any)
	local s = ctx.s
	local c = ctx.tgt()
	for side = -1, 1, 2 do
		local cf = CFrame.lookAt(c + V3(0, side * 0.9 * s, 0), c + V3(0, side * 0.9 * s, 0) - ctx.dir) * CFrame.Angles(0, 0, if side > 0 then -PI * 0.5 else PI * 0.5)
		local arc = crescent(ctx, cf, 1.1 * s, 0.3 * s, WHITE, PI * 0.8, 0.5)
		for _, p in arc do
			tween(p, 0.12, { CFrame = p.CFrame - V3(0, side * 0.5 * s, 0), Transparency = 1 })
		end
	end
end

-- Kratzer: drei parallele Linien quer über das Ziel.
function Blocks.claw(ctx: any)
	local s = ctx.s
	local c = ctx.tgt()
	local side = ctx.dir:Cross(Vector3.yAxis)
	for i = -1, 1 do
		local off = side * i * 0.6 * s
		local line = bar(ctx, c + off + V3(0, 1.4 * s, 0) - ctx.dir * 0.3, c + off - V3(0, 1.2 * s, 0) - ctx.dir * 0.3, 0.16 * s, ctx.c1, 0, 0.5)
		tween(line, 0.25, { Transparency = 1 })
	end
end

-- Dumpfer Aufprall: kleiner Ring und Staubwölkchen.
function Blocks.thud(ctx: any)
	local s = ctx.s
	local ring, st = hoop(ctx, CF(ctx.ground() + V3(0, 0.15, 0)), 1 * s, ctx.c1, 0.12, 0.15, 0.6)
	growHoop(ring, st, 0.3, 5 * s)
	puff(ctx, ctx.ground() + V3(0, 0.4, 0), 8, {
		Texture = TEX.smoke,
		Color = cs(Color3.fromRGB(160, 140, 120)),
		Size = ns(1 * s, 2 * s),
		Transparency = ns(0.3, 1),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(3 * s, 5 * s),
		SpreadAngle = Vector2.new(80, 10),
		LightEmission = 0,
	})
end

-- Kleiner Funkenschlag.
function Blocks.spark(ctx: any)
	puff(ctx, ctx.tgt(), 10, {
		Texture = TEX.fireSpark,
		Color = cs(ctx.c1, WHITE),
		Size = ns(0.3 * ctx.s, 0),
		Lifetime = NumberRange.new(0.2, 0.4),
		Speed = NumberRange.new(6 * ctx.s, 12 * ctx.s),
		SpreadAngle = Vector2.new(60, 60),
	})
end

-- Federn (Vögel, gefiederte Jäger).
function Blocks.feathers(ctx: any)
	puff(ctx, ctx.tgt(), 10, {
		Color = cs(ctx.c1, WHITE),
		Size = ns(0.6 * ctx.s, 0.3 * ctx.s),
		Lifetime = NumberRange.new(0.8, 1.2),
		Speed = NumberRange.new(3 * ctx.s, 6 * ctx.s),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, -3, 0),
		RotSpeed = NumberRange.new(-180, 180),
		LightEmission = 0.2,
	})
end

-- Blätter (Pflanzenfresser, Dschungel).
function Blocks.leaves(ctx: any)
	puff(ctx, ctx.tgt(), 12, {
		Color = cs(ctx.c1, ctx.c2),
		Size = ns(0.5 * ctx.s, 0.3 * ctx.s),
		Lifetime = NumberRange.new(0.8, 1.3),
		Speed = NumberRange.new(4 * ctx.s, 8 * ctx.s),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, -4, 0),
		RotSpeed = NumberRange.new(-300, 300),
		LightEmission = 0.2,
	})
end

-- Luftblasen (Wassertiere).
function Blocks.bubbles(ctx: any)
	puff(ctx, ctx.tgt(), 14, {
		Color = cs(ctx.c1, WHITE),
		Size = ns(0.35 * ctx.s, 0.6 * ctx.s),
		Transparency = ns(0.2, 1),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(2 * ctx.s, 5 * ctx.s),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = V3(0, 8, 0),
		LightEmission = 0.3,
	})
end

-------------------------------------------------------------------------------- AFTER (Nachglühen)

-- awakening-burst (Ende): Flammen-Zungen flackern am Ziel und sinken.
function Blocks.flames(ctx: any)
	local s = ctx.s
	local p = ctx.ground()
	local count = ctx.n(5)
	for i = 1, count do
		local base = p + V3((rand() - 0.5) * 3 * s, 0, (rand() - 0.5) * 3 * s)
		local h = (2 + rand() * 2) * s
		local f = part(ctx, { Shape = Enum.PartType.Ball, Size = V3(1.4 * s, h, 1.4 * s), CFrame = CF(base + V3(0, h * 0.5, 0)), Color = if i % 2 == 0 then ctx.c1 else ctx.c2, Transparency = 0.2, Life = 1.6 })
		tween(f, 1.2, { Size = V3(0.3, h * 0.3, 0.3), CFrame = CF(base + V3(0, h * 1.2, 0)), Transparency = 1 }, Enum.EasingStyle.Sine)
	end
end

function Blocks.smoke(ctx: any)
	puff(ctx, ctx.tgt(), 10, {
		Texture = TEX.smoke,
		Color = cs(Color3.fromRGB(70, 65, 60)),
		Size = ns(2.5 * ctx.s, 5 * ctx.s),
		Transparency = ns(0.4, 1),
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(1 * ctx.s, 3 * ctx.s),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, 2, 0),
		LightEmission = 0,
	})
end

function Blocks.mist(ctx: any)
	puff(ctx, ctx.ground() + V3(0, 0.5, 0), 14, {
		Texture = TEX.smoke,
		Color = cs(ctx.c1),
		Size = ns(3 * ctx.s, 5 * ctx.s),
		Transparency = ns(0.55, 1),
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(1 * ctx.s, 2 * ctx.s),
		SpreadAngle = Vector2.new(180, 5),
		LightEmission = 0.2,
	})
end

function Blocks.sparkles(ctx: any)
	puff(ctx, ctx.tgt(), 20, {
		Texture = TEX.spark,
		Color = cs(ctx.c1, ctx.c2),
		Size = ns(0.6 * ctx.s, 0),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(2 * ctx.s, 6 * ctx.s),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, 3, 0),
	})
end

-- Glühender Boden, der langsam erkaltet.
function Blocks.glow(ctx: any)
	local s = ctx.s
	local plate = disc(ctx, ctx.ground() + V3(0, 0.08, 0), 6 * s, 0.1, ctx.c1, 0.55, 2.5)
	tween(plate, 2, { Transparency = 1, Color = Color3.fromRGB(60, 30, 20) })
end

-- Secret: Regenbogen-Glitzer (Stil-Guide: Regenbogenrand, Glitzer).
function Blocks.rainbow(ctx: any)
	local s = ctx.s
	for i = 0, 5 do
		ctx.later(i * 0.05, function()
			puff(ctx, ctx.tgt(), 6, {
				Texture = TEX.spark,
				Color = cs(Color3.fromHSV(i / 6, 0.8, 1)),
				Size = ns(0.8 * s, 0),
				Lifetime = NumberRange.new(0.8, 1.3),
				Speed = NumberRange.new(6 * s, 12 * s),
				SpreadAngle = Vector2.new(180, 180),
			})
		end)
	end
end

-------------------------------------------------------------------------------- Abwehr-Varianten
-- Blockiert: Effekt prallt an einem Schild vor dem Ziel ab.
function Blocks.deflect(ctx: any)
	local s = ctx.s
	local p = ctx.tgt() - ctx.dir * ctx.tgtReach * 0.6
	local shield = disc(ctx, p, 1 * s, 0.15, Color3.fromRGB(120, 255, 160), 0.2, 0.8)
	shield.CFrame = CFrame.lookAt(p, p + ctx.dir) * CFrame.Angles(0, PI * 0.5, 0)
	tween(shield, 0.3, { Size = V3(0.15, 6 * s, 6 * s), Transparency = 1 })
	puff(ctx, p, 14, {
		Texture = TEX.fireSpark,
		Color = cs(WHITE, Color3.fromRGB(120, 255, 160)),
		Size = ns(0.4 * s, 0),
		Lifetime = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(10 * s, 18 * s),
		SpreadAngle = Vector2.new(60, 60),
	})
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
	flames = "after", smoke = "after", mist = "after", sparkles = "after", glow = "after", rainbow = "after",
} :: { [string]: string }

--- Flugzeit je Reise-Baustein (Sekunden vor dem Einschlag, in denen er startet).
Blocks.TRAVEL_TIME = {
	beam = 0.22, comet = 0.45, missiles = 0.5, bolt = 0.25, blades = 0.4, tracer = 0.1, spikes = 0.45, crack = 0.4,
	wave = 0.5, meteor = 0.6, chain = 0.2, breath = 0.45, quake = 0.4, spiral = 0.45,
} :: { [string]: number }

return Blocks
