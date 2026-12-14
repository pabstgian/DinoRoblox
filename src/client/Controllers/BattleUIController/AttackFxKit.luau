--!strict
--[[
	BattleUIController/AttackFxKit.luau – gemeinsame Teile der Angriffs-Effekte (Politur 14.12.2026).

	Alle Bausteine in AttackFxBlocks.luau bauen auf diesen Teilen auf, damit die Effekte aus einem Guss wirken:
	    Kit.glow      weiche Glüh-Kugel: fast weisser Kern, Effektfarbe aussen, transparenter Rand (Partikel-Sprite)
	    Kit.flash     kurzer weisser Lichtblitz (Einschlag)
	    Kit.star      Leuchtstern mit Strahlen (Sprite), springt kurz über und setzt sich
	    Kit.softRing  weiche Schockwelle flach am Boden oder senkrecht (Sprite)
	    Kit.hoop      scharfer hohler Leuchtring (SurfaceGui-Kreis), Kit.growHoop lässt ihn wachsen und verblassen
	    Kit.streak    spitz zulaufende Linie (dick am Kopf, haarfein am Schwanz), Kit.streakOut fällt zur Linie zusammen
	    Kit.arc       runder Bogen: "blade" (Klinge, vom Ansatz zur Spitze dünner) oder "moon" (Sichel), Kit.wipe
	                  blendet von hinten nach vorn aus
	    Kit.lightning dünner, heller, flackernder Blitz mit weichem Schein
	    Kit.sparks    Funkenstoss mit Schwerkraft (gestreckte Funken)
	    Kit.inward / Kit.outward   Lichtstreifen, die in einen Punkt gesaugt werden bzw. radial wegschiessen
	    Kit.tween     Ein-/Ausblenden und Bewegen über die Angriffs-Uhr; nichts wird gelöscht, solange es noch läuft
	    Kit.animate   eigene Kurve je Bild (k = 0..1)
	Texturen: nur Roblox-eigene (rbxasset://textures/particles/…), keine Uploads.
	Zeit: alles läuft über Shared.Animations.Clock (Zeitlupe, Pause und Bild-für-Bild im Angriffs-Labor). Partikel
	folgen über TimeScale, Schweife (Trail) über ihre Lebensdauer; beim Einzelbild ziehen Partikel nur ungefähr mit.
	Lebenszeit: Kit.part/Kit.life räumen über die Uhr auf (kein Debris), ein laufendes Ausblenden verlängert sie.
]]

local TweenService = game:GetService("TweenService") -- nur GetValue (Easing-Kurven)

local Clock = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Animations"):WaitForChild("Clock") :: ModuleScript
) :: any

local Kit = {}
Kit.Clock = Clock

local V3 = Vector3.new
local CF = CFrame.new
local rand = math.random
local PI = math.pi
local WHITE = Color3.new(1, 1, 1)

local TEX = {
	glow = "rbxasset://textures/particles/explosion01_implosion_main.dds", -- weicher runder Lichtpunkt
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds", -- weicher Ring
	star = "rbxasset://textures/particles/sparkles_main.dds", -- Stern mit Strahlen
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	fireSpark = "rbxasset://textures/particles/fire_sparks_main.dds",
}
Kit.TEX = TEX

-------------------------------------------------------------------------------- Lebenszeit
local lifeTimer: { [Instance]: any } = setmetatable({}, { __mode = "k" }) :: any
local lifeEnd: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

--- Objekt nach `seconds` Uhr-Sekunden entfernen (ersetzt eine frühere Frist).
function Kit.life(inst: Instance, seconds: number)
	local old = lifeTimer[inst]
	if old then
		old:cancel()
	end
	lifeEnd[inst] = Clock.now() + seconds
	lifeTimer[inst] = Clock.delay(seconds, function()
		lifeTimer[inst] = nil
		lifeEnd[inst] = nil
		if inst.Parent ~= nil then
			inst:Destroy()
		end
	end)
end

--- Frist des Trägers (das Objekt selbst oder ein Vorfahr mit Frist) auf mindestens `seconds` verlängern.
local function extend(inst: Instance, seconds: number)
	local node: Instance? = inst
	for _ = 1, 6 do
		if node == nil then
			return
		end
		local at = lifeEnd[node]
		if at ~= nil then
			if at < Clock.now() + seconds then
				Kit.life(node, seconds)
			end
			return
		end
		node = node.Parent
	end
end
Kit.extend = extend

-------------------------------------------------------------------------------- Tweens über die Uhr
type Tw = {
	inst: Instance,
	t: number,
	dur: number,
	style: Enum.EasingStyle,
	dir: Enum.EasingDirection,
	props: { [string]: { any } }?,
	fn: ((number, number) -> ())?,
	done: (() -> ())?,
}
local tweens: { Tw } = {}
local owner: { [Instance]: { [string]: Tw } } = setmetatable({}, { __mode = "k" }) :: any
local stopTweens: (() -> ())? = nil

local function lerpValue(a: any, b: any, k: number): any
	local t = typeof(a)
	if t == "number" then
		return a + (b - a) * k
	elseif t == "Vector3" or t == "CFrame" or t == "Color3" or t == "UDim2" or t == "Vector2" then
		return a:Lerp(b, k)
	end
	return if k >= 1 then b else a
end

local function applyTween(tw: Tw, dt: number): boolean
	tw.t += dt
	local a = math.clamp(tw.t / tw.dur, 0, 1)
	local e = TweenService:GetValue(a, tw.style, tw.dir)
	local props = tw.props
	if props then
		local inst: any = tw.inst
		for name, pair in props do
			inst[name] = lerpValue(pair[1], pair[2], e)
		end
	end
	if tw.fn then
		tw.fn(e, a)
	end
	return a >= 1
end

local function stepTweens(dt: number)
	local i = 1
	while i <= #tweens do
		local tw = tweens[i]
		local finished = true
		if tw.inst.Parent ~= nil then
			local ok, result = pcall(applyTween, tw, dt)
			if ok then
				finished = result
			else
				warn(`[AttackFx] Tween: {tostring(result)}`)
			end
		end
		if finished then
			-- hinten nachrücken (Reihenfolge egal)
			tweens[i] = tweens[#tweens]
			tweens[#tweens] = nil
			local own = owner[tw.inst]
			if own and tw.props then
				for name in tw.props do
					if own[name] == tw then
						own[name] = nil
					end
				end
			end
			if tw.done and tw.inst.Parent ~= nil then
				local ok, err = pcall(tw.done)
				if not ok then
					warn(`[AttackFx] Tween-Ende: {tostring(err)}`)
				end
			end
		else
			i += 1
		end
	end
	if #tweens == 0 and stopTweens then
		stopTweens()
		stopTweens = nil
	end
end

local function addTween(tw: Tw)
	table.insert(tweens, tw)
	if stopTweens == nil then
		stopTweens = Clock.listen(stepTweens)
	end
end

--[[
	Eigenschaften über die Uhr zum Ziel führen (wie TweenService, aber mit Zeitlupe/Pause). Ein neuer Tween auf
	dieselbe Eigenschaft löst den alten ab. Die Frist des Objekts wird so verlängert, dass es nicht mitten im
	Ausblenden verschwindet.
]]
function Kit.tween(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, done: (() -> ())?)
	local dur = math.max(seconds, 0.01)
	local props = {}
	local own = owner[inst]
	if own == nil then
		own = {}
		owner[inst] = own
	end
	for name, target in goal do
		local old = own[name]
		if old and old.props then
			old.props[name] = nil
		end
		props[name] = { (inst :: any)[name], target }
	end
	local tw: Tw = {
		inst = inst,
		t = 0,
		dur = dur,
		style = style or Enum.EasingStyle.Quad,
		dir = dir or Enum.EasingDirection.Out,
		props = props,
		done = done,
	}
	for name in props do
		own[name] = tw
	end
	extend(inst, dur + 0.05)
	addTween(tw)
end

--- fn(e, k) je Bild: e = Kurvenwert (Easing), k = Zeitanteil 0..1. Endet, wenn `inst` entfernt wird.
function Kit.animate(inst: Instance, seconds: number, fn: (number, number) -> (), style: Enum.EasingStyle?, dir: Enum.EasingDirection?, done: (() -> ())?)
	local dur = math.max(seconds, 0.01)
	extend(inst, dur + 0.05)
	addTween({
		inst = inst,
		t = 0,
		dur = dur,
		style = style or Enum.EasingStyle.Linear,
		dir = dir or Enum.EasingDirection.Out,
		fn = fn,
		done = done,
	})
end

-------------------------------------------------------------------------------- Partikel und Schweife folgen der Uhr
local emitters: { [ParticleEmitter]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local trails: { [Trail]: number } = setmetatable({}, { __mode = "k" }) :: any

local function particleScale(): number
	return if Clock.paused() then 0 else Clock.scale()
end

Clock.onChange(function(scale: number, paused: boolean)
	local k = if paused then 0 else scale
	for e in emitters do
		e.TimeScale = k
	end
	for tr, base in trails do
		tr.Lifetime = if k <= 0 then 20 else math.min(base / k, 20)
	end
end)
-- Einzelbild bei Pause: Partikel für die Dauer des Schritts kurz laufen lassen (ungefähr, nicht bildgenau)
Clock.onManual(function(dt: number)
	if not Clock.paused() then
		return
	end
	for e in emitters do
		e.TimeScale = 1
	end
	task.delay(dt, function()
		if Clock.paused() then
			for e in emitters do
				e.TimeScale = 0
			end
		end
	end)
end)

-------------------------------------------------------------------------------- Grundteile
--[[
	Verankertes Effekt-Teil im Ordner der Arena. props: beliebige Eigenschaften, dazu
	    Class   Klassenname (Standard "Part")     Life    Sekunden bis zum Entfernen (Standard 4)
	    FadeIn  Sekunden Einblenden von unsichtbar auf die angegebene Transparency
]]
function Kit.part(ctx: any, props: { [string]: any }): BasePart
	local p: any = Instance.new(props.Class or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	-- kein Neon als Standard (wirkte mit Bloom grell); wer leuchten soll, bekommt einen weichen Schein darum
	p.Material = Enum.Material.SmoothPlastic
	p.Locked = true
	for k, v in props do
		if k ~= "Class" and k ~= "Life" and k ~= "FadeIn" then
			p[k] = v
		end
	end
	local fadeIn = props.FadeIn
	if fadeIn then
		local target = p.Transparency
		p.Transparency = 1
		p.Parent = ctx.folder
		ctx.add(p)
		Kit.life(p, props.Life or 4)
		Kit.tween(p, fadeIn, { Transparency = target })
		return p
	end
	p.Parent = ctx.folder
	ctx.add(p)
	Kit.life(p, props.Life or 4)
	return p
end

--- Unsichtbarer Träger mit Attachment (für Beams, Partikel, Licht).
function Kit.anchor(ctx: any, pos: Vector3 | CFrame, life: number?): (BasePart, Attachment)
	local cf: CFrame = if typeof(pos) == "CFrame" then pos else CF(pos :: Vector3)
	local p = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = cf, Transparency = 1, Life = life })
	local a = Instance.new("Attachment")
	a.Parent = p
	return p, a
end

function Kit.ns(a: number, b: number?): NumberSequence
	return NumberSequence.new(a, b or a)
end

function Kit.cs(a: Color3, b: Color3?): ColorSequence
	return ColorSequence.new(a, b or a)
end

local function seq(points: { { number } }): NumberSequence
	local kps = table.create(#points)
	for i, p in points do
		kps[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(kps)
end
Kit.seq = seq

function Kit.emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.LightEmission = 0.75
	e.LightInfluence = 0
	e.Texture = TEX.glow
	for k, v in props do
		(e :: any)[k] = v
	end
	e.TimeScale = particleScale()
	emitters[e] = true
	e.Parent = parent
	return e
end

--- Partikel-Stoss an einem Punkt.
function Kit.puff(ctx: any, pos: Vector3 | CFrame, count: number, props: { [string]: any }): ParticleEmitter
	local life = 3
	local lt = props.Lifetime
	if typeof(lt) == "NumberRange" then
		life = lt.Max + 0.3
	end
	local holder = Kit.anchor(ctx, pos, life)
	local e = Kit.emitter(holder, props)
	e:Emit(ctx.n(count))
	return e
end

--- Schweif hinter einem bewegten Teil, läuft spitz aus und verblasst.
function Kit.trail(p: BasePart, color: Color3, width: number, life: number, color2: Color3?): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = V3(0, width * 0.5, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = V3(0, -width * 0.5, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.25, color),
		ColorSequenceKeypoint.new(1, color2 or color),
	})
	tr.Transparency = seq({ { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } })
	tr.WidthScale = seq({ { 0, 1 }, { 0.4, 0.55 }, { 1, 0 } })
	tr.FaceCamera = true
	tr.MinLength = 0.05
	trails[tr] = life
	local k = particleScale()
	tr.Lifetime = if k <= 0 then 20 else math.min(life / k, 20)
	tr.Parent = p
	return tr
end

--- Lichtblitz (ab Qualität 1), klingt weich aus.
function Kit.light(ctx: any, pos: Vector3, color: Color3, range: number, seconds: number, brightness: number?)
	if ctx.q < 1 then
		return
	end
	local holder = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos), Transparency = 1, Life = seconds + 0.2 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(range, 60)
	light.Brightness = math.min(brightness or 4, 8) * 0.3 -- gedämpft: Modelle behalten ihre Farbe
	light.Shadows = false
	light.Parent = holder
	Kit.tween(light, seconds, { Brightness = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-------------------------------------------------------------------------------- Weiche Sprites (Glühen, Stern, Ring)
local function sprite(holder: Instance, tex: string, life: number, size: NumberSequence, alpha: NumberSequence, color: ColorSequence, extra: { [string]: any }?): ParticleEmitter
	local props: { [string]: any } = {
		Texture = tex,
		Lifetime = NumberRange.new(life),
		Speed = NumberRange.new(0.001),
		Size = size,
		Transparency = alpha,
		Color = color,
		LockedToPart = true,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	local e = Kit.emitter(holder, props)
	e:Emit(1)
	return e
end

--[[
	Weiche Glüh-Kugel: Farbschein (wächst von size×from auf size, dann auf size×to) und fast weisser Kern.
	opts: life (0.4)  from (0.35)  to (1.25)  peak (Zeitanteil des Höhepunkts, 0.18)  alpha (kleinste Transparenz, 0)
	      hold (bleibt bis kurz vor Schluss stehen)  core (false = ohne Kern)  color2 (Farbe am Ende)
	      le (LightEmission, 1; 0 = deckend statt leuchtend)  follow (() -> Vector3, folgt je Bild)  z (ZOffset)
	Rückgabe: der Träger (bewegbar; mit ihm verschwindet die Kugel).
]]
function Kit.glow(ctx: any, pos: Vector3, size: number, color: Color3, opts: { [string]: any }?): BasePart
	local o: { [string]: any } = opts or {}
	local life: number = o.life or 0.4
	local from: number = o.from or 0.35
	local to: number = o.to or 1.25
	local peak: number = math.clamp(o.peak or 0.18, 0.02, 0.8)
	-- weiches Glühen: nie ganz deckend, kleiner Kern
	local alpha: number = math.max(o.alpha or 0, 0.3)
	local holder = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos), Transparency = 1, Life = life + 0.15 })
	local sizeSeq: NumberSequence
	local alphaSeq: NumberSequence
	if o.hold then
		sizeSeq = seq({ { 0, size * from }, { 0.85, size }, { 1, size * to } })
		alphaSeq = seq({ { 0, 1 }, { 0.08, alpha }, { 0.85, alpha }, { 1, 1 } })
	else
		sizeSeq = seq({ { 0, size * from }, { peak, size }, { 1, size * to } })
		alphaSeq = seq({ { 0, 1 }, { peak * 0.5, alpha }, { peak + (1 - peak) * 0.35, alpha + (1 - alpha) * 0.3 }, { 1, 1 } })
	end
	local colorSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.45)),
		ColorSequenceKeypoint.new(math.min(peak + 0.1, 0.9), color),
		ColorSequenceKeypoint.new(1, o.color2 or color),
	})
	local le = o.le or 0.7
	sprite(holder, TEX.glow, life, sizeSeq, alphaSeq, colorSeq, { LightEmission = le, ZOffset = o.z or 0 })
	if o.core ~= false then
		local coreSize: NumberSequence
		if o.hold then
			coreSize = seq({ { 0, size * from * 0.28 }, { 0.85, size * 0.28 }, { 1, size * 0.18 } })
		else
			coreSize = seq({ { 0, size * from * 0.3 }, { peak, size * 0.3 }, { 1, size * 0.18 } })
		end
		sprite(holder, TEX.glow, life * (if o.hold then 1 else 0.75), coreSize, alphaSeq, Kit.cs(color:Lerp(WHITE, 0.8)), { LightEmission = 0.8, ZOffset = (o.z or 0) + 0.05 })
	end
	local follow = o.follow
	if follow then
		ctx.step(function(_dt: number, t: number)
			if holder.Parent == nil then
				return false
			end
			holder.CFrame = CF(follow())
			return t < life
		end)
	end
	return holder
end

--- Kurzer weisser Lichtblitz (Einschlag): schnell da, schnell weg.
function Kit.flash(ctx: any, pos: Vector3, size: number, color: Color3?, seconds: number?): BasePart
	return Kit.glow(ctx, pos, size, (color or WHITE):Lerp(WHITE, 0.3), { life = seconds or 0.16, from = 0.5, to = 1.5, peak = 0.25, core = true, z = 0.3 })
end

--[[
	Leuchtstern (Sprite mit Strahlen): springt kurz über die Zielgrösse und setzt sich, dann verblasst er.
	opts: life (0.4)  spin (Grad/s)  white (false = ohne weissen Innenstern)
]]
function Kit.star(ctx: any, pos: Vector3, size: number, color: Color3, opts: { [string]: any }?): BasePart
	local o: { [string]: any } = opts or {}
	local life: number = o.life or 0.4
	local holder = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(pos), Transparency = 1, Life = life + 0.15 })
	local sizeSeq = seq({ { 0, size * 0.25 }, { 0.18, size * 1.18 }, { 0.38, size }, { 1, size * 0.85 } })
	local alphaSeq = seq({ { 0, 0.45 }, { 0.12, 0.25 }, { 0.45, 0.4 }, { 1, 1 } })
	local rot = rand() * 360
	local spin = o.spin or 40
	sprite(holder, TEX.star, life, sizeSeq, alphaSeq, Kit.cs(color), { Rotation = NumberRange.new(rot), RotSpeed = NumberRange.new(spin), ZOffset = 0.4 })
	if o.white ~= false then
		local inner = seq({ { 0, size * 0.1 }, { 0.18, size * 0.5 }, { 0.38, size * 0.4 }, { 1, size * 0.28 } })
		sprite(holder, TEX.star, life * 0.8, inner, alphaSeq, Kit.cs(color:Lerp(WHITE, 0.7)), { Rotation = NumberRange.new(rot + 22.5), RotSpeed = NumberRange.new(-spin), ZOffset = 0.5 })
	end
	return holder
end

--[[
	Weiche Schockwelle: Ring-Sprite, das von d0 auf d1 wächst (bremst aus) und verblasst.
	cf: Lage; die Y-Achse ist die Normale des Rings (CFrame.new(pos) = flach am Boden).
	opts: alpha (0.15)  tex (TEX.ring; TEX.glow = weiche Scheibe)  le (1)  color2
]]
function Kit.softRing(ctx: any, cf: CFrame | Vector3, d0: number, d1: number, color: Color3, life: number, opts: { [string]: any }?): BasePart
	local o: { [string]: any } = opts or {}
	local at: CFrame = if typeof(cf) == "CFrame" then cf else CF(cf :: Vector3)
	local holder = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = at, Transparency = 1, Life = life + 0.15 })
	local tex = o.tex or TEX.ring
	-- der Ring der Textur liegt bei etwa 62 % der Sprite-Breite
	local k = if tex == TEX.ring then 1 / 0.62 else 1
	local a = o.alpha or 0.15
	local sizeSeq = seq({
		{ 0, d0 * k },
		{ 0.3, (d0 + (d1 - d0) * 0.62) * k },
		{ 0.65, (d0 + (d1 - d0) * 0.9) * k },
		{ 1, d1 * k },
	})
	local alphaSeq = seq({ { 0, 1 }, { 0.08, a }, { 0.5, a + (1 - a) * 0.35 }, { 1, 1 } })
	sprite(holder, tex, life, sizeSeq, alphaSeq, Kit.cs(color, o.color2 or color), {
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = o.le or 0.7,
	})
	return holder
end

--[[
	Hohler Leuchtring: unsichtbare flache Platte (Y-Achse = Normale) mit einem Kreis-Umriss als SurfaceGui auf
	beiden Seiten. Grösse über die Platte (X/Z = Durchmesser) tweenbar, der Ring wird dabei mit dicker (wie eine
	Schockwelle). width = Ringbreite als Anteil des Durchmessers. Blendet in wenigen Bildern ein.
]]
function Kit.hoop(ctx: any, cf: CFrame, diameter: number, color: Color3, width: number?, transparency: number?, life: number?): (BasePart, { UIStroke })
	local p = Kit.part(ctx, { Size = V3(diameter, 0.05, diameter), CFrame = cf, Transparency = 1, Life = life })
	-- feine Linie statt breitem Band (Politur): 40 % der gewünschten Breite
	local w = math.clamp((width or 0.08) * 0.4, 0.004, 0.4)
	local strokes = {}
	local target = transparency or 0
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.CanvasSize = Vector2.new(256, 256)
		sg.LightInfluence = 0
		sg.Brightness = 1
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
		st.Transparency = 1
		st.Parent = f
		f.Parent = sg
		sg.Parent = p
		st:SetAttribute("T", target)
		table.insert(strokes, st)
		Kit.tween(st, 0.05, { Transparency = target })
	end
	return p, strokes
end

--- Ring wachsen lassen (Durchmesser, bremst aus) und ausblenden; danach ist er weg.
function Kit.growHoop(p: BasePart, strokes: { UIStroke }, seconds: number, diameter: number, goalCf: CFrame?)
	local goal: { [string]: any } = { Size = V3(diameter, 0.05, diameter) }
	if goalCf then
		goal.CFrame = goalCf
	end
	Kit.tween(p, seconds, goal, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	for _, st in strokes do
		-- kurz einblenden, dann quadratisch ausblenden (ein Tween auf Transparency würde das Einblenden überschreiben)
		local target = st:GetAttribute("T") or 0
		local thick = st.Thickness
		Kit.animate(st, seconds, function(_e: number, k: number)
			st.Thickness = thick * (1 - 0.75 * k)
			st.Transparency = 1 - (1 - target) * math.min(k / 0.12, 1) * (1 - k * k)
		end)
	end
	Kit.life(p, seconds + 0.05)
end

--- Ausrichtung für einen senkrechten Ring, dessen Normale in Richtung `dir` zeigt.
function Kit.facing(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-PI * 0.5, 0, 0)
end

-------------------------------------------------------------------------------- Linien und Bögen (Beams)
local function mkBeam(parent: Instance, a0: Attachment, a1: Attachment, color: Color3, w0: number, w1: number, alpha: NumberSequence, segments: number?): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = w0
	b.Width1 = w1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 0.7
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = segments or 1
	b.Transparency = alpha
	b.Parent = parent
	return b
end

export type Shape = {
	part: BasePart,
	a0: Attachment,
	a1: Attachment,
	beams: { { beam: Beam, w0: number, w1: number, alpha: NumberSequence, u0: number, u1: number } },
}

local function addBeam(shape: Shape, a0: Attachment, a1: Attachment, color: Color3, w0: number, w1: number, alpha: NumberSequence, segments: number?, u0: number?, u1: number?): Beam
	local b = mkBeam(shape.part, a0, a1, color, w0, w1, alpha, segments)
	table.insert(shape.beams, { beam = b, w0 = w0, w1 = w1, alpha = alpha, u0 = u0 or 0, u1 = u1 or 1 })
	return b
end

--[[
	Spitz zulaufende Linie von a (Schwanz, haarfein, verblasst) nach b (Kopf, dick). Farbrand + weisser Kern,
	ab Qualität 1 ein weicher Schein darum.
	opts: life (0.5)  tail (Breite am Schwanz als Anteil, 0)  core (false = ohne Kern)  glow (false = ohne Schein)
	      both (true = an beiden Enden spitz)
]]
function Kit.streak(ctx: any, a: Vector3, b: Vector3, width: number, color: Color3, opts: { [string]: any }?): Shape
	local o: { [string]: any } = opts or {}
	local part = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(a), Transparency = 1, Life = o.life or 0.5 })
	local a0 = Instance.new("Attachment")
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Parent = part
	a1.WorldPosition = b
	local shape: Shape = { part = part, a0 = a0, a1 = a1, beams = {} }
	local tail = o.tail or 0
	local fade = seq({ { 0, 1 }, { 0.3, 0.35 }, { 0.7, 0 }, { 1, 0 } })
	if o.both then
		local mid = Instance.new("Attachment")
		mid.Parent = part
		mid.WorldPosition = a:Lerp(b, 0.6)
		shape.a1 = a1
		local head = seq({ { 0, 0 }, { 1, 0.2 } })
		addBeam(shape, a0, mid, color, 0, width, fade)
		addBeam(shape, mid, a1, color, width, 0, head)
		if o.core ~= false then
			addBeam(shape, a0, mid, WHITE, 0, width * 0.4, fade)
			addBeam(shape, mid, a1, WHITE, width * 0.4, 0, head)
		end
		return shape
	end
	if o.glow ~= false and ctx.q >= 1 then
		local halo = addBeam(shape, a0, a1, color, width * 2.6 * math.max(tail, 0.15), width * 2.6, seq({ { 0, 1 }, { 0.5, 0.75 }, { 1, 0.55 } }))
		halo.Texture = TEX.glow
		halo.TextureMode = Enum.TextureMode.Stretch
		halo.TextureLength = 1
		halo.Brightness = 1
	end
	addBeam(shape, a0, a1, color, width * tail, width, fade)
	if o.core ~= false then
		addBeam(shape, a0, a1, WHITE, width * tail * 0.4, width * 0.42, fade)
	end
	return shape
end

--- Enden einer Linie versetzen (Weltpunkte).
function Kit.setStreak(shape: Shape, a: Vector3?, b: Vector3?)
	if a then
		shape.a0.WorldPosition = a
	end
	if b then
		shape.a1.WorldPosition = b
	end
end

--- Breite aller Beams einer Form auf den Anteil k setzen (Anschwellen, Zusammenfallen).
function Kit.setWidth(shape: Shape, k: number)
	for _, e in shape.beams do
		e.beam.Width0 = e.w0 * k
		e.beam.Width1 = e.w1 * k
	end
end

--- Form fällt in `seconds` zur Linie zusammen und erlischt (danach entfernt).
function Kit.streakOut(shape: Shape, seconds: number)
	Kit.animate(shape.part, seconds, function(e: number)
		Kit.setWidth(shape, 1 - e)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Kit.life(shape.part, seconds + 0.03)
end

--[[
	Runder Bogen in der XY-Ebene von cf: Kreis mit `radius`, von Winkel a0 bis a1 (Bogenmass).
	mode "blade": Klinge, am Ansatz (a0) breit, zur Spitze (a1) haarfein, heller Kern.
	mode "moon":  Sichel, in der Mitte breit, an beiden Enden spitz.
	Der Träger (shape.part) lässt sich als Ganzes bewegen und drehen.
	opts: life (0.6)  mode ("blade")  core (false = ohne Kern)  glow (false = ohne Schein)  coreColor
]]
function Kit.arc(ctx: any, cf: CFrame, radius: number, a0: number, a1: number, width: number, color: Color3, opts: { [string]: any }?): Shape
	local o: { [string]: any } = opts or {}
	local part = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = cf, Transparency = 1, Life = o.life or 0.6 })
	local dirSign = if a1 >= a0 then 1 else -1
	local function att(angle: number): Attachment
		local a = Instance.new("Attachment")
		local pos = V3(math.cos(angle) * radius, math.sin(angle) * radius, 0)
		local tan = V3(-math.sin(angle), math.cos(angle), 0) * dirSign
		a.CFrame = CFrame.fromMatrix(pos, tan, Vector3.zAxis:Cross(tan))
		a.Parent = part
		return a
	end
	local segs = if ctx.q >= 2 then 28 elseif ctx.q >= 1 then 20 else 12
	local coreColor = o.coreColor or WHITE
	local shape: Shape
	local function curve(b: Beam, span: number)
		local k = 4 / 3 * math.tan(math.abs(span) / 4) * radius
		b.CurveSize0 = k
		b.CurveSize1 = k
	end
	if o.mode == "moon" then
		local mid = (a0 + a1) * 0.5
		local A, M, B = att(a0), att(mid), att(a1)
		shape = { part = part, a0 = A, a1 = B, beams = {} }
		local flat = seq({ { 0, 0.05 }, { 1, 0.05 } })
		if o.glow ~= false and ctx.q >= 1 then
			local soft = seq({ { 0, 0.75 }, { 1, 0.75 } })
			curve(addBeam(shape, A, M, color, 0, width * 2.4, soft, segs, 0, 0.5), mid - a0)
			curve(addBeam(shape, M, B, color, width * 2.4, 0, soft, segs, 0.5, 1), a1 - mid)
		end
		curve(addBeam(shape, A, M, color, 0, width, flat, segs, 0, 0.5), mid - a0)
		curve(addBeam(shape, M, B, color, width, 0, flat, segs, 0.5, 1), a1 - mid)
		if o.core ~= false then
			curve(addBeam(shape, A, M, coreColor, 0, width * 0.4, flat, segs, 0, 0.5), mid - a0)
			curve(addBeam(shape, M, B, coreColor, width * 0.4, 0, flat, segs, 0.5, 1), a1 - mid)
		end
	else
		local A, B = att(a0), att(a1)
		shape = { part = part, a0 = A, a1 = B, beams = {} }
		-- Ansatz blendet kurz ein (kein stumpfes Ende), Spitze läuft auf Breite 0
		local base = seq({ { 0, 1 }, { 0.14, 0.05 }, { 1, 0 } })
		if o.glow ~= false and ctx.q >= 1 then
			curve(addBeam(shape, A, B, color, width * 2.4, 0, seq({ { 0, 1 }, { 0.2, 0.72 }, { 1, 0.72 } }), segs), a1 - a0)
		end
		curve(addBeam(shape, A, B, color, width, 0, base, segs), a1 - a0)
		if o.core ~= false then
			curve(addBeam(shape, A, B, coreColor, width * 0.42, 0, base, segs), a1 - a0)
		end
	end
	return shape
end

--[[
	Form von hinten (Anfang) nach vorn (Spitze) ausblenden; danach entfernt. Der Kopf leuchtet am längsten.
]]
function Kit.wipe(shape: Shape, seconds: number)
	Kit.animate(shape.part, seconds, function(e: number)
		local k = e * 1.2
		for _, entry in shape.beams do
			local kk = (k - entry.u0) / math.max(entry.u1 - entry.u0, 1e-3)
			local last = entry.alpha.Keypoints[#entry.alpha.Keypoints].Value
			local rest = last + (1 - last) * e * 0.6
			if kk >= 0.98 then
				entry.beam.Transparency = NumberSequence.new(1)
			elseif kk > 0.01 then
				local soft = math.min(kk + 0.2, 0.99)
				entry.beam.Transparency = seq({ { 0, 1 }, { kk, 1 }, { soft, rest }, { 1, rest } })
			end
		end
	end, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	Kit.life(shape.part, seconds + 0.03)
end

--- Zufälliger Einheitsvektor (optional nach oben gewichtet).
function Kit.randDir(up: number?): Vector3
	local v = V3(rand() * 2 - 1, (rand() * 2 - 1) + (up or 0), rand() * 2 - 1)
	if v.Magnitude < 1e-3 then
		return Vector3.yAxis
	end
	return v.Unit
end

--[[
	Blitz von a nach b: dünner weisser Kern, weicher Farbschein, zackig und flackernd; springt einmal um.
	life = Sekunden sichtbar. opts: branch (false = ohne Seitenast)
]]
function Kit.lightning(ctx: any, a: Vector3, b: Vector3, color: Color3, width: number, jitter: number, life: number, opts: { [string]: any }?)
	local o: { [string]: any } = opts or {}
	local dist = (b - a).Magnitude
	local segs = math.clamp(math.floor(dist / math.max(jitter * 1.6, 0.6)), 3, if ctx.q >= 2 then 9 elseif ctx.q >= 1 then 7 else 5)
	local part = Kit.part(ctx, { Size = V3(0.2, 0.2, 0.2), CFrame = CF(a), Transparency = 1, Life = life + 0.1 })
	local atts = table.create(segs + 1)
	local function scatter()
		for i = 0, segs do
			local p = a:Lerp(b, i / segs)
			if i > 0 and i < segs then
				p += Kit.randDir() * jitter * (0.5 + rand() * 0.6)
			end
			atts[i + 1].WorldPosition = p
		end
	end
	for i = 0, segs do
		local att = Instance.new("Attachment")
		att.Parent = part
		atts[i + 1] = att
	end
	scatter()
	local list: { { beam: Beam, w0: number, w1: number } } = {}
	local glowAlpha = seq({ { 0, 0.6 }, { 1, 0.6 } })
	local coreAlpha = seq({ { 0, 0 }, { 1, 0 } })
	for i = 1, segs do
		local last = i == segs
		local taper = if last then 0.15 else 1
		if ctx.q >= 1 then
			local g = mkBeam(part, atts[i], atts[i + 1], color, width * 4, width * 4 * taper, glowAlpha)
			table.insert(list, { beam = g, w0 = width * 4, w1 = width * 4 * taper })
		end
		local c = mkBeam(part, atts[i], atts[i + 1], color:Lerp(WHITE, 0.75), width, width * taper, coreAlpha)
		table.insert(list, { beam = c, w0 = width, w1 = width * taper })
	end
	if o.branch ~= false and ctx.q >= 2 and segs >= 4 then
		-- kurzer Seitenast ab einem Knick in der Mitte
		local from = atts[math.floor(segs / 2) + 1]
		local tip = Instance.new("Attachment")
		tip.Parent = part
		tip.WorldPosition = from.WorldPosition + ((b - a).Unit + Kit.randDir()) * dist * 0.18
		local c = mkBeam(part, from, tip, color:Lerp(WHITE, 0.75), width * 0.7, 0, coreAlpha)
		table.insert(list, { beam = c, w0 = width * 0.7, w1 = 0 })
	end
	local jumped = false
	Kit.animate(part, life, function(_e: number, k: number)
		if not jumped and k >= 0.45 then
			jumped = true
			if ctx.q >= 1 then
				scatter()
			end
		end
		-- Flackern, zum Ende hin dünner
		local f = (0.65 + rand() * 0.7) * (1 - k * k)
		for _, e in list do
			e.beam.Width0 = e.w0 * f
			e.beam.Width1 = e.w1 * f
		end
	end)
end

--[[
	Funkenstoss: gestreckte, leuchtende Funken, die im Bogen fallen (Schwerkraft, Luftwiderstand).
	opts: speed (14)  life (0.55)  size (0.5)  spread (Grad, 180)  dir (Vector3, Hauptrichtung)  gravity (36)
	      color2 (Farbe am Ende)  le (1)
]]
function Kit.sparks(ctx: any, pos: Vector3, count: number, color: Color3, opts: { [string]: any }?): ParticleEmitter
	local o: { [string]: any } = opts or {}
	local speed: number = o.speed or 14
	local life: number = o.life or 0.55
	local size: number = o.size or 0.5
	local spread: number = o.spread or 180
	local dir: Vector3? = o.dir
	local at: CFrame = if dir then CFrame.lookAt(pos, pos + dir) else CF(pos)
	local e = Kit.puff(ctx, at, count, {
		Texture = TEX.glow,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.3, color),
			ColorSequenceKeypoint.new(1, o.color2 or color),
		}),
		Size = seq({ { 0, size }, { 0.6, size * 0.6 }, { 1, 0 } }),
		Squash = Kit.ns(2.2),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = NumberRange.new(life * 0.6, life),
		Speed = NumberRange.new(speed * 0.55, speed),
		SpreadAngle = Vector2.new(spread, spread),
		Acceleration = V3(0, -(o.gravity or 36), 0),
		Drag = 2,
		LightEmission = o.le or 0.8,
		EmissionDirection = Enum.NormalId.Front,
	})
	return e
end

--[[
	Lichtstreifen strömen von einer Kugelschale in die Mitte (Aufladen). Rückgabe: (Träger, Emitter); der Träger
	wird je Bild an die Quelle gesetzt (follow), der Emitter läuft bis Kit.stop.
]]
function Kit.inward(ctx: any, pos: Vector3, radius: number, color: Color3, rate: number, seconds: number, opts: { [string]: any }?): (BasePart, ParticleEmitter)
	local o: { [string]: any } = opts or {}
	local life: number = o.life or 0.28
	local holder = Kit.part(ctx, { Size = V3(radius * 2, radius * 2, radius * 2), CFrame = CF(pos), Transparency = 1, Life = seconds + life + 0.2, Shape = Enum.PartType.Ball })
	local e = Kit.emitter(holder, {
		Texture = TEX.glow,
		Color = Kit.cs(color, WHITE),
		Size = seq({ { 0, 0 }, { 0.25, o.size or radius * 0.12 }, { 1, (o.size or radius * 0.12) * 0.4 } }),
		Transparency = seq({ { 0, 1 }, { 0.2, 0 }, { 0.85, 0 }, { 1, 1 } }),
		Squash = Kit.ns(2.6),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = NumberRange.new(life * 0.8, life),
		Speed = NumberRange.new(radius / life * 0.85, radius / life),
		Rate = rate,
		Enabled = true,
	})
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	ctx.later(seconds, function()
		e.Enabled = false
	end)
	return holder, e
end

--- Lichtstreifen schiessen radial von einer kleinen Kugel weg (Sprint, Sprung, Druckwelle).
function Kit.outward(ctx: any, pos: Vector3, radius: number, color: Color3, rate: number, seconds: number, opts: { [string]: any }?): (BasePart, ParticleEmitter)
	local o: { [string]: any } = opts or {}
	local life: number = o.life or 0.3
	local holder = Kit.part(ctx, { Size = V3(radius, radius, radius), CFrame = CF(pos), Transparency = 1, Life = seconds + life + 0.2, Shape = Enum.PartType.Ball })
	local speed: number = o.speed or radius * 6
	local e = Kit.emitter(holder, {
		Texture = TEX.glow,
		Color = Kit.cs(WHITE, color),
		Size = seq({ { 0, (o.size or radius * 0.14) * 0.5 }, { 0.3, o.size or radius * 0.14 }, { 1, 0 } }),
		Transparency = seq({ { 0, 1 }, { 0.15, 0 }, { 0.7, 0.2 }, { 1, 1 } }),
		Squash = Kit.ns(2.8),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = NumberRange.new(life * 0.7, life),
		Speed = NumberRange.new(speed * 0.7, speed),
		Rate = rate,
		Enabled = true,
	})
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	ctx.later(seconds, function()
		e.Enabled = false
	end)
	return holder, e
end

--- Teile weich ausblenden (optional mit weiteren Zielen), danach entfernt.
function Kit.fade(list: { BasePart }, seconds: number, extra: { [string]: any }?)
	for _, p in list do
		local goal: { [string]: any } = { Transparency = 1 }
		if extra then
			for k, v in extra do
				goal[k] = v
			end
		end
		Kit.tween(p, seconds, goal, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Kit.life(p, seconds + 0.03)
	end
end

--[[
	Brocken fliegt im Bogen (Schwerkraft), dreht sich und verblasst am Ende. vel = Startgeschwindigkeit.
]]
function Kit.toss(p: BasePart, vel: Vector3, seconds: number, gravity: number?)
	local start = p.CFrame
	local g = gravity or 60
	local spin = V3(rand() * 6 - 3, rand() * 6 - 3, rand() * 6 - 3)
	local base = p.Transparency
	Kit.animate(p, seconds, function(_e: number, k: number)
		local t = k * seconds
		p.CFrame = (start + vel * t + V3(0, -0.5 * g * t * t, 0)) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		if k > 0.6 then
			p.Transparency = base + (1 - base) * (k - 0.6) / 0.4
		end
	end)
	Kit.life(p, seconds + 0.03)
end

return Kit
