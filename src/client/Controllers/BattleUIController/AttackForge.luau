--!nonstrict
--[[
	BattleUIController/AttackForge.luau – Werkstatt für echte 3D-Angriffe (Angriffe "krass" 19.12.2026).

	Baut aus einfachen Teilen grosse Gebilde (Geister-Kiefer, Krallen, Hörner, Keulen, Kristalle, Wellen …), bewegt
	sie als Gruppe und lässt sie in Splitter zerspringen. Die fertigen Szenen stehen in AttackScenes.luau.

	Regeln:
	  Zeit      alles läuft über ctx.step / ctx.later (Angriffs-Uhr: Zeitlupe und Pause im Labor gehen mit).
	  Farben    nur aus ctx.c1 / ctx.c2 (Farbvarianten wie Gold, Neon, Galaxy, Shadow und Rainbow bleiben erkennbar).
	  Aufräumen jede Gruppe und jeder Splitter meldet sich bei ctx.onStop an. K.O., Abbruch und Kampfende räumen auf.
	  Handy     ctx.q 0/1: weniger Splitter (ctx.n), weniger Einzelteile (ctx.q), keine Schatten, Teile werden
	            wiederverwendet (Vorrat `pool`).
	  Boden     nichts liegt als leuchtende Fläche auf dem Arena-Boden (Wunsch des Nutzers).
]]

local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent:WaitForChild("AttackFxKit"))

local F = {}
F.Kit = Kit

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, max, min, clamp, floor = math.sin, math.cos, math.max, math.min, math.clamp, math.floor
local PI = math.pi
local rand = math.random
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local M = Enum.Material

-------------------------------------------------------------------------------- Kurven
--- Anteil von t zwischen a und b (0..1).
function F.seg(t, a, b)
	if b <= a then
		return if t >= b then 1 else 0
	end
	return clamp((t - a) / (b - a), 0, 1)
end
function F.out(k) return 1 - (1 - k) ^ 3 end
function F.inn(k) return k * k * k end
function F.io(k) return k * k * (3 - 2 * k) end
--- Springt kurz über das Ziel und setzt sich.
function F.back(k)
	local c = 1.70158
	local x = k - 1
	return 1 + (c + 1) * x * x * x + c * x * x
end
function F.rnd(a, b) return a + (b - a) * rand() end

-------------------------------------------------------------------------------- Stoffe
-- mat Grundmaterial · tr Durchsicht · shard Splitterform · grav Schwerkraft · puff Teilchenart
F.EL = {
	-- Neon nur an den Kanten (edge): Flächen mit Schattierung, sonst sieht man die Form nicht
	fire = { mat = M.SmoothPlastic, tr = 0.04, shard = "cube", grav = -6, puff = "fire", edge = M.Neon },
	lava = { mat = M.Slate, tr = 0, shard = "chunk", grav = 70, puff = "fire", edge = M.Neon },
	rock = { mat = M.Slate, tr = 0, shard = "chunk", grav = 80, puff = "dust", edge = M.Slate },
	bone = { mat = M.SmoothPlastic, tr = 0, shard = "shard", grav = 70, puff = "dust", edge = M.SmoothPlastic },
	ice = { mat = M.Ice, tr = 0.1, shard = "shard", grav = 55, puff = "snow", edge = M.SmoothPlastic },
	crystal = { mat = M.Foil, tr = 0.08, shard = "shard", grav = 45, puff = "star", edge = M.Neon },
	metal = { mat = M.Metal, tr = 0, shard = "shard", grav = 75, puff = "spark", edge = M.Neon },
	water = { mat = M.SmoothPlastic, tr = 0.22, shard = "drop", grav = 60, puff = "drop", edge = M.SmoothPlastic },
	wind = { mat = M.SmoothPlastic, tr = 0.4, shard = "leaf", grav = 4, puff = "wind", edge = M.Neon },
	leaf = { mat = M.Grass, tr = 0, shard = "leaf", grav = 12, puff = "leaf", edge = M.SmoothPlastic },
	feather = { mat = M.SmoothPlastic, tr = 0.05, shard = "leaf", grav = 9, puff = "wind", edge = M.Neon },
	sand = { mat = M.Sand, tr = 0, shard = "cube", grav = 60, puff = "dust", edge = M.Sand },
	mud = { mat = M.Mud, tr = 0, shard = "drop", grav = 80, puff = "dust", edge = M.Mud },
	snow = { mat = M.Snow, tr = 0, shard = "cube", grav = 40, puff = "snow", edge = M.Snow },
	gas = { mat = M.SmoothPlastic, tr = 0.2, shard = "drop", grav = 10, puff = "gas", edge = M.Neon },
	storm = { mat = M.SmoothPlastic, tr = 0.08, shard = "shard", grav = 20, puff = "spark", edge = M.Neon },
	void = { mat = M.SmoothPlastic, tr = 0.05, shard = "shard", grav = -10, puff = "gas", edge = M.Neon },
	spirit = { mat = M.SmoothPlastic, tr = 0.2, shard = "shard", grav = 12, puff = "star", edge = M.Neon },
	sun = { mat = M.SmoothPlastic, tr = 0, shard = "cube", grav = 8, puff = "star", edge = M.Neon },
	wood = { mat = M.Wood, tr = 0, shard = "shard", grav = 70, puff = "leaf", edge = M.Wood },
}
function F.el(name) return F.EL[name] or F.EL.spirit end

--- Sechs Stufen dunkel -> hell aus den beiden Angriffsfarben.
function F.pal(ctx)
	if ctx.pal then
		return ctx.pal
	end
	-- blasse Farben (Eis, Frost) kräftiger machen: die Arena ist hell, sonst wird die Szene rein weiss
	local function deepen(c)
		local h, s, v = c:ToHSV()
		return if s > 0.05 and s < 0.5 and v > 0.75 then Color3.fromHSV(h, 0.58, v * 0.9) else c
	end
	local c1, c2 = deepen(ctx.c1), deepen(ctx.c2)
	local hot = if ctx.variant == "Shadow" then c2:Lerp(WHITE, 0.2) else c2:Lerp(WHITE, 0.7)
	-- dunkles Gelb wirkt oliv: Schattenstufen von Gold und Gelb Richtung Orange drehen
	local h, s, v = c1:ToHSV()
	local shade = if h > 0.1 and h < 0.19 and s > 0.35 then Color3.fromHSV(h - 0.035, min(s * 1.1, 1), v) else c1
	ctx.pal = { shade:Lerp(BLACK, if shade == c1 then 0.68 else 0.5), shade:Lerp(BLACK, if shade == c1 then 0.36 else 0.14), c1, c1:Lerp(c2, 0.5), c2, hot }
	return ctx.pal
end

local GROUND = {
	Land = { Color3.fromRGB(112, 84, 58), M.Slate },
	Wasser = { Color3.fromRGB(205, 182, 128), M.Sand },
	Luft = { Color3.fromRGB(206, 216, 235), M.SmoothPlastic },
}
--- Farbe und Material der Bodenbrocken dieser Arena (leicht in der Angriffsfarbe getönt).
function F.ground(ctx)
	local g = GROUND[ctx.arenaType] or GROUND.Land
	return g[1]:Lerp(ctx.c1, 0.14), g[2]
end

-------------------------------------------------------------------------------- Vorrat an Teilen
local pool = { Part = {}, WedgePart = {}, CornerWedgePart = {} }
local POOL_MAX = 260
local function take(class)
	local list = pool[class]
	local p = table.remove(list)
	if p == nil then
		p = Instance.new(class)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Locked = true
		p.Name = "AttackForge"
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	return p
end
local function give(p)
	if #p:GetChildren() > 0 then
		p:ClearAllChildren()
	end
	local list = pool[p.ClassName]
	local ok = pcall(function() p.Parent = nil end)
	if ok and list and #list < POOL_MAX then
		table.insert(list, p)
	else
		p:Destroy()
	end
end
--- Vorrat leeren (Labor, Prüfung).
function F.clearPool()
	for _, list in pool do
		for _, p in list do
			p:Destroy()
		end
		table.clear(list)
	end
end
function F.poolSize() return #pool.Part + #pool.WedgePart + #pool.CornerWedgePart end

local SHAPE = { Ball = Enum.PartType.Ball, Cyl = Enum.PartType.Cylinder, Block = Enum.PartType.Block }
local function make(ctx, class, size, cf, color, mat, tr)
	local shape = SHAPE[class]
	local p = take(if class == "Wedge" then "WedgePart" elseif class == "Corner" then "CornerWedgePart" else "Part")
	if p.ClassName == "Part" then
		p.Shape = shape or Enum.PartType.Block
	end
	p.Size = size
	p.Color = color
	p.Material = mat or M.SmoothPlastic
	p.Transparency = tr or 0
	p.Reflectance = 0
	p.CFrame = cf
	p.Parent = ctx.folder
	return p
end
F.make = make

-------------------------------------------------------------------------------- Gruppe (Gebilde aus vielen Teilen)
local Group = {}
Group.__index = Group

--- Neues Gebilde an cf mit Grösse k (Versätze und Grössen der Teile werden mit k vervielfacht).
function F.group(ctx, cf, k)
	local g = setmetatable({ ctx = ctx, cf = cf, k = k or 1, parts = {}, offs = {}, sizes = {}, trs = {}, cfs = {} }, Group)
	g.stop = function()
		g:free()
	end
	ctx.onStop(g.stop)
	return g
end

local function place(g, off)
	return g.cf * (CF(off.Position * g.k) * off.Rotation)
end

--- Teil hinzufügen. class: "Block", "Ball", "Cyl" (Achse X), "Wedge", "Corner". Masse in Einheiten der Gruppe.
function Group:add(class, size, off, color, mat, tr)
	local p = make(self.ctx, class, size * self.k, place(self, off), color, mat, tr)
	local i = #self.parts + 1
	self.parts[i], self.offs[i], self.sizes[i], self.trs[i] = p, off, size, tr or 0
	return p, i
end

--- Dreieck (Zahn, Stachel, Platte): Fuss an off, Spitze nach +Y, Breite entlang Z, Dicke entlang X.
function Group:tri(off, w, h, t, color, mat, tr)
	self:add("Wedge", V3(t, h, w * 0.5), off * CF(0, h * 0.5, -w * 0.25), color, mat, tr)
	self:add("Wedge", V3(t, h, w * 0.5), off * CF(0, h * 0.5, w * 0.25) * ANG(0, PI, 0), color, mat, tr)
end

--- Vierkantspitze (Pyramide) aus vier Eckkeilen; Handy: flaches Dreieck.
function Group:spike(off, w, h, color, mat, tr)
	if self.ctx.q < 2 then
		self:tri(off, w, h, w * 0.55, color, mat, tr)
		return
	end
	for i = 0, 3 do
		self:add("Corner", V3(w * 0.5, h, w * 0.5), off * ANG(0, i * PI * 0.5, 0) * CF(-w * 0.25, h * 0.5, w * 0.25), color, mat, tr)
	end
end

--- Gebogenes Horn / Kralle / Rippe: Start an off in Richtung +Y, biegt sich um `bend` (Bogenmass) nach -Z.
function Group:horn(off, len, wid, bend, n, cBase, cTip, mat, tr, flat)
	n = if self.ctx.q < 1 then max(2, floor(n * 0.6)) else n
	local cf = off
	local step = len / (n + 0.8)
	for i = 1, n do
		local k = (i - 1) / n
		local w = wid * (1 - k * 0.72)
		cf *= ANG(-bend / n, 0, 0)
		self:add("Block", V3(w * (flat or 1), step * 1.18, w), cf * CF(0, step * 0.5, 0), cBase:Lerp(cTip, k), mat, tr)
		cf *= CF(0, step, 0)
	end
	self:tri(cf * ANG(-bend / n, 0, 0), wid * 0.34, step * 1.3, wid * 0.3 * (flat or 1), cTip, mat, tr)
	return cf
end

--- Lage und Grösse setzen.
function Group:set(cf, k)
	if self.dead then
		return
	end
	local resize = k ~= nil and math.abs(k - self.k) > 1e-3
	self.cf = cf or self.cf
	if resize then
		self.k = max(k, 0.01)
	end
	local cfs, offs, parts = self.cfs, self.offs, self.parts
	for i, off in offs do
		cfs[i] = place(self, off)
	end
	if resize then
		for i, p in parts do
			p.Size = self.sizes[i] * self.k
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

--- Durchsicht: x = 0 wie gebaut, 1 unsichtbar.
function Group:alpha(x)
	for i, p in self.parts do
		p.Transparency = self.trs[i] + (1 - self.trs[i]) * x
	end
end

function Group:free()
	if self.dead then
		return
	end
	self.dead = true
	self.ctx.offStop(self.stop)
	for _, p in self.parts do
		give(p)
	end
	table.clear(self.parts)
end

--- Weich verschwinden (Schrumpfen und Ausblenden).
function Group:vanish(sec, shrink)
	local k0 = self.k
	F.run(self.ctx, sec, function(k)
		self:alpha(k * k)
		if shrink then
			self:set(nil, k0 * (1 - 0.6 * k))
		end
	end, function()
		self:free()
	end)
end

--- Zerspringt: jedes Teil fliegt von `center` weg. o = { speed, up, grav, life, ground, dir, push }
function Group:burst(center, o)
	if self.dead then
		return
	end
	o = o or {}
	local list = {}
	local speed = o.speed or 16
	for _, p in self.parts do
		local d = p.Position - center
		d = if d.Magnitude > 0.05 then d.Unit else Kit.randDir(0.4)
		local v = d * speed * F.rnd(0.5, 1.15) + V3(0, (o.up or 8) * F.rnd(0.5, 1.2), 0)
		if o.dir then
			v += o.dir * (o.push or speed * 0.5) * F.rnd(0.6, 1.2)
		end
		table.insert(list, { p = p, v = v })
	end
	table.clear(self.parts)
	self.dead = true
	self.ctx.offStop(self.stop)
	F.debris(self.ctx, list, o)
end

-------------------------------------------------------------------------------- Ablauf
--- fn(k, t, dt) je Bild über `sec` Sekunden (k = 0..1), danach done().
function F.run(ctx, sec, fn, done)
	sec = max(sec, 0.016)
	fn(0, 0, 0)
	ctx.step(function(dt, t)
		local k = min(t / sec, 1)
		fn(k, t, dt)
		if k >= 1 then
			if done then
				done()
			end
			return false
		end
		return true
	end)
end

-------------------------------------------------------------------------------- Splitter
--- Fliegende Teile rechnen: Schwerkraft, Drehung, ein Aufprall am Boden, am Ende schrumpfen, dann zurück in den Vorrat.
function F.debris(ctx, list, o)
	if #list == 0 then
		return
	end
	local grav, ground, drag = o.grav or 60, o.ground, o.drag or 0.6
	local maxLife = 0
	-- Normalangriff: Splitter sind kurz da und schrumpfen sofort, damit der Dino frei bleibt
	local span = if ctx.small then 0.5 else 1
	local shrinkAt = if ctx.small then 0.1 else 0.6
	for _, e in list do
		e.pos = e.p.Position
		e.rot = e.p.CFrame.Rotation
		e.axis = Kit.randDir()
		e.spin = e.spin or F.rnd(3, 12)
		e.life = (o.life or 0.75) * F.rnd(0.65, 1.1) * span
		e.size = e.p.Size
		e.half = min(e.size.X, e.size.Y, e.size.Z) * 0.5
		maxLife = max(maxLife, e.life)
	end
	local freed = false
	local function freeAll()
		if freed then
			return
		end
		freed = true
		for _, e in list do
			if not e.gone then
				e.gone = true
				give(e.p)
			end
		end
	end
	ctx.onStop(freeAll)
	ctx.step(function(dt, t)
		if freed then
			return false
		end
		local ps, cs = {}, {}
		local f = max(1 - drag * dt, 0)
		for _, e in list do
			if not e.gone then
				if t >= e.life then
					e.gone = true
					give(e.p)
				else
					e.v = V3(e.v.X * f, e.v.Y - grav * dt, e.v.Z * f)
					local pos = e.pos + e.v * dt
					if ground and pos.Y < ground + e.half and e.v.Y < 0 then
						pos = V3(pos.X, ground + e.half, pos.Z)
						e.v = V3(e.v.X * 0.45, -e.v.Y * 0.28, e.v.Z * 0.45)
						e.spin *= 0.4
					end
					e.pos = pos
					e.rot = CFrame.fromAxisAngle(e.axis, e.spin * dt) * e.rot
					local k = t / e.life
					if k > shrinkAt then
						e.p.Size = e.size * max(1 - (k - shrinkAt) / (1 - shrinkAt), 0.04)
					end
					table.insert(ps, e.p)
					table.insert(cs, CF(pos) * e.rot)
				end
			end
		end
		if #ps > 0 then
			Workspace:BulkMoveTo(ps, cs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		if t >= maxLife then
			ctx.offStop(freeAll)
			freeAll()
			return false
		end
		return true
	end)
end

local SHARD = {
	chunk = function(s) return "Block", V3(F.rnd(0.6, 1.2), F.rnd(0.5, 1), F.rnd(0.6, 1.2)) * s end,
	cube = function(s) local a = F.rnd(0.35, 0.8) * s return "Block", V3(a, a, a) end,
	shard = function(s) return "Wedge", V3(F.rnd(0.15, 0.3), F.rnd(0.9, 1.9), F.rnd(0.35, 0.7)) * s end,
	drop = function(s) local a = F.rnd(0.3, 0.85) * s return "Ball", V3(a, a, a) end,
	leaf = function(s) return "Block", V3(F.rnd(0.35, 0.6), 0.07, F.rnd(0.7, 1.2)) * s end,
}
--[[
	Splitterwolke. o = { el (Stoffname), size, speed, up, dir + cone (Richtung, Streuung 0..1), life, ground, colors,
	shape, mat, tr, radius (Start auf einer Kugel), ring (Start im Kreis am Boden) }
]]
function F.shards(ctx, pos, count, o)
	o = o or {}
	local el = F.el(o.el)
	local pal = o.colors or F.pal(ctx)
	local fn = SHARD[o.shape or el.shard] or SHARD.chunk
	local size = o.size or ctx.s
	local speed = o.speed or 18
	local list = {}
	local n = ctx.n(count)
	for i = 1, n do
		local class, sz = fn(size)
		local d
		if o.ring then
			local a = (i + rand() * 0.6) / n * PI * 2
			d = V3(cos(a), 0, sin(a))
		else
			d = Kit.randDir(0.25)
		end
		if o.dir then
			d = (o.dir + d * (o.cone or 0.5)).Unit
		end
		local c = pal[rand(min(2, #pal), #pal)]
		local edge = rand() < 0.3
		local p = make(ctx, class, sz, CF(pos + d * (o.radius or size * 0.5)) * ANG(rand() * 6, rand() * 6, rand() * 6),
			c, o.mat or (if edge then el.edge else el.mat), o.tr or el.tr)
		table.insert(list, { p = p, v = d * speed * F.rnd(0.45, 1.15) + V3(0, (o.up or speed * 0.35) * F.rnd(0.5, 1.2), 0) })
	end
	F.debris(ctx, list, { grav = o.grav or el.grav, ground = o.ground, life = o.life or 0.8, drag = o.drag })
end

-------------------------------------------------------------------------------- Teilchen-Stösse je Stoff
local TEX = Kit.TEX
--- Weicher Stoss: kind = "fire", "dust", "snow", "drop", "wind", "leaf", "gas", "star", "spark".
function F.puff(ctx, pos, kind, count, size, speed, o)
	o = o or {}
	local pal = F.pal(ctx)
	local c = o.color or pal[3]
	if kind == "spark" or kind == "drop" then
		Kit.sparks(ctx, pos, count, if kind == "drop" then pal[6] else pal[5], { speed = speed, size = size * 0.22, life = 0.55, gravity = if kind == "drop" then 50 else 30, dir = o.dir, spread = o.spread })
		return
	end
	local tex, le, fade, acc, squash, c2 = TEX.smoke, 0, 0.35, V3(0, 2, 0), 0, c
	if kind == "fire" then
		tex, le, fade, acc, c, c2 = TEX.fire, 0.75, 0.1, V3(0, 14, 0), pal[5], pal[3]
	elseif kind == "dust" then
		c = o.color or (F.ground(ctx)):Lerp(WHITE, 0.25)
		c2 = c
	elseif kind == "snow" then
		c, c2, acc = pal[6], pal[6], V3(0, -3, 0)
	elseif kind == "gas" then
		c, c2, fade, acc = pal[3], pal[2], 0.4, V3(0, 5, 0)
	elseif kind == "star" then
		tex, le, fade, c, c2 = TEX.star, 0.8, 0.1, pal[5], pal[6]
	elseif kind == "wind" then
		c, c2, fade = pal[6], pal[5], 0.6
	elseif kind == "leaf" then
		c, c2, fade, acc = pal[3], pal[2], 0.5, V3(0, -2, 0)
	end
	Kit.puff(ctx, if o.dir then CFrame.lookAt(pos, pos + o.dir) else pos, count, {
		Texture = tex,
		Color = ColorSequence.new(c, c2),
		LightEmission = le,
		LightInfluence = if le > 0 then 0 else 0.6,
		Size = Kit.seq({ { 0, size * 0.35 }, { 0.35, size }, { 1, size * (if tex == TEX.star then 0 else 1.35) } }),
		Transparency = Kit.seq({ { 0, fade }, { 0.5, fade + (1 - fade) * 0.45 }, { 1, 1 } }),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-70, 70),
		Lifetime = NumberRange.new((o.life or 0.8) * 0.6, o.life or 0.8),
		Speed = NumberRange.new(speed * 0.4, speed),
		SpreadAngle = Vector2.new(o.spread or 180, o.spread or 180),
		EmissionDirection = Enum.NormalId.Front,
		Drag = 3,
		Acceleration = acc,
	})
end

--- Laufende Teilchen an einem bewegten Punkt (Sog, Glut, Nebel) für sec Sekunden.
function F.stream(ctx, getPos, kind, rate, size, sec)
	local pal = F.pal(ctx)
	local fire = kind == "fire"
	local star = kind == "star" or kind == "spark"
	local holder = Kit.anchor(ctx, getPos(), sec + 1)
	local e = Kit.emitter(holder, {
		Texture = if fire then TEX.fire elseif star then TEX.star else TEX.smoke,
		Color = ColorSequence.new(if fire then pal[5] else pal[4], pal[3]),
		LightEmission = if fire or star then 0.75 else 0,
		LightInfluence = if fire or star then 0 else 0.6,
		Size = Kit.seq({ { 0, size * 0.4 }, { 0.4, size }, { 1, size * (if star then 0 else 1.2) } }),
		Transparency = Kit.seq({ { 0, 1 }, { 0.15, if fire then 0.2 else 0.5 }, { 1, 1 } }),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
		Lifetime = NumberRange.new(0.35, 0.7),
		Speed = NumberRange.new(size * 0.3, size * 1.2),
		SpreadAngle = Vector2.new(180, 180),
		Rate = max(2, rate * ({ [0] = 0.35, [1] = 0.65, [2] = 1 })[ctx.q]),
		Enabled = true,
	})
	F.run(ctx, sec, function()
		if holder.Parent then
			holder.CFrame = CF(getPos())
		end
	end, function()
		e.Enabled = false
	end)
end

--- Schweif an einem Teil: wie Kit.trail, aber farbig statt weiss und halb durchsichtig (verdeckt die Dinos nicht).
function F.trail(p, color, width, life, color2)
	local tr = Kit.trail(p, color, width, life, color2)
	tr.LightEmission = 0.4
	tr.Color = ColorSequence.new(color, color2 or color)
	tr.Transparency = Kit.seq({ { 0, 0.35 }, { 0.5, 0.7 }, { 1, 1 } })
	return tr
end

-------------------------------------------------------------------------------- Richtungen und Masse
--- Grundgrösse der Szene nach dem Ziel (damit kleine und riesige Ziele gleich gut getroffen aussehen).
-- Riesige Angreifer gegen kleine Ziele: die Szene wächst mit dem Angreifer mit, sonst geht sie neben ihm unter.
function F.size(ctx)
	local tgt = ctx.tgtHeight * 0.55 + ctx.tgtReach * 0.45
	local own = ctx.height * 0.55 + ctx.reach * 0.45
	if ctx.small then
		-- Normalangriff (kommt fast jede Sekunde): nie grösser als das Ziel, sonst verdecken die Teile den Dino
		return clamp(min(max(tgt, own * 0.2), tgt * 1.1), 2, 16) * clamp(ctx.s / max(clamp(ctx.height / 6, 0.6, 3.2), 0.1), 0.6, 1)
	end
	-- Deckel 17: zwei Riesen gegeneinander würden sonst das ganze Bild mit Teilen füllen
	return min(clamp(max(tgt, own * 0.42), 2.6, 22) * clamp(ctx.s / max(clamp(ctx.height / 6, 0.6, 3.2), 0.1), 0.6, 1.7), 17)
end
--- Lage am Boden des Ziels; -Z zeigt vom Angreifer weg, +X nach rechts.
function F.base(ctx)
	local g = ctx.ground()
	return CFrame.lookAt(g, g + ctx.dir)
end
--- Punkt am Boden zwischen Angreifer (0) und Ziel (1).
function F.along(ctx, k, side)
	local a, b = ctx.home(), ctx.ground()
	a += ctx.dir * ctx.reach * 0.6
	local p = a:Lerp(b, k)
	if side then
		p += ctx.dir:Cross(Vector3.yAxis) * side
	end
	return p
end

return F
