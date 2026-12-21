--!strict
--[[
	Upscale/Tempel – Ausbau der Drachenwelt "Tempel" (Vertrag: siehe Upscale): goldener Himmelstempel über den Wolken.
	Leitidee wie die Lava in Feuer: türkises Wasser als Lichtlinien (channel) ordnet Boden, Stufen und Mauern.
	Farben: Türkis-Mauern, heller Marmor, Lapis-Boden, Gold; Feuerschalen als warmer Gegenpol.
	Lobby: Sonnen-Mosaik um das Portal, Wege mit Lichtrinnen, zwei Wasserläufe vom Tempel-Tor über die Tribüne, Brunnen,
	       Wasserfälle über die Inselkante, Kuppel-Pavillons, Pflanzkübel mit Büschen und Blüten.
	Arena: Sonnenhof (Lapis-Achteck mit Goldstrahlen), Wasserläufe aus Becken, Wandbrunnen und Stufentempel zur Mitte,
	       aufgehende Sonne hinter dem Drachen, Obelisken, Kuppeltürme, hängende Gärten, Feuerschalen.
	Matte Flächen: Material Plaster (siehe MATTE), sonst spiegelt sich die tiefe Sonne als weisser Fleck auf dem Boden.
	Bestehende Teile werden nur umgefärbt oder bekommen ein anderes Material (absolute Werte, mehrfach aufrufbar).
]]
local World = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad
local TAU = math.pi * 2
local hex = Color3.fromHex

local CREAM = hex("#F4E3BC")
local SAND = hex("#E4C990")
local WARM = hex("#C2935A")
local TEAL = hex("#1FA79E")
local TEALD = hex("#17716F")
local GOLD = hex("#FFC531")
local GOLDD = hex("#D9961C")
local JUNGLE = hex("#2E8B3D")
local LEAF = hex("#5DBB45")
local WATER = hex("#6ADDF8")
local GLOW = hex("#2FD9D2")
local WHITE = Color3.new(1, 1, 1)
local IVORY = hex("#F3E7CC")
local LAPIS = hex("#0F7C95")
local LAPIS2 = hex("#0C5F76")
-- Plaster dunkelt ab: für matte Flächen hellere Töne als für glatte Teile
local MARBLE = hex("#FFF6E2")
local WALL = hex("#1C8C8A")
local WALL_JOINT = hex("#146462")
local BANNER = hex("#F0B32A")
local SUN = hex("#FFDC5E")
local SUN2 = hex("#F2A51E")

-- Wasser als Licht (wie die Lava in Feuer): Neon wirkt heller als der Farbwert, darum dunkel gewählte Stufen.
local AQUA = { hex("#063E48"), hex("#0B6C78"), hex("#12A0A6"), hex("#25CFC8"), hex("#7CF0E2"), hex("#DFFFF6") }
--- 0 = tiefes Wasser, 1 = fast weiss.
local function aqua(t: number): Color3
	local f = math.clamp(t, 0, 1) * (#AQUA - 1)
	local i = math.min(math.floor(f), #AQUA - 2)
	return AQUA[i + 1]:Lerp(AQUA[i + 2], f - i)
end

local STONE = { material = "Sandstone" }
local STONE_SOLID = { material = "Sandstone", collide = true }
local NEON = { material = "Neon" }
local WATER_OPTS = { transparency = 0.08 }
local LEAF_OPTS = { material = "LeafyGrass" }
--- Plaster hat eine eigene Rauheits-Textur: matt, auch bei tiefer Sonne (Sand, Rock, SmoothPlastic spiegeln sie weiss).
local MATTE = { material = "Plaster" }
local MATTE_SOLID = { material = "Plaster", collide = true }

--- Bestehende Teile eines Unterordners nach Namen umfärben.
local function recolor(folder: Instance, sub: string, map: { [string]: Color3 })
	local f = folder:FindFirstChild(sub)
	if f == nil then
		return
	end
	for _, d in f:GetDescendants() do
		local c = map[d.Name]
		if c and d:IsA("BasePart") then
			d.Color = c
		end
	end
end

--- Liegende Raute (Boden-Intarsie).
local function lozenge(k: any, ctx: any, x: number, z: number, w: number, l: number, yaw: number, top: number, color: Color3)
	k.part(ctx, "UpLozenge", CF(x, top - 0.1, z) * ANG(0, yaw, 0) * ANG(0, rad(45), 0), V3(w, 0.2, l), color)
end

--- Scheibe mit waagrechter Achse (Blick nach lokal Z), Mitte cf.
local function plate(k: any, ctx: any, name: string, cf: CFrame, d: number, t: number, color: Color3, opts: any?)
	return k.part(ctx, name, cf * ANG(0, math.pi / 2, 0), V3(t, d, d), color, k.with(opts, "shape", "Cylinder"))
end

--- Rechtwinkliger Keil flach am Boden: r = Ecke mit rechtem Winkel (x, z), a und b = andere Ecken.
local function flatTri(k: any, ctx: any, name: string, r: Vector3, a: Vector3, b: Vector3, y0: number, y1: number, color: Color3, opts: any?)
	local ra, rb = a - r, b - r
	local yv, zv = ra.Unit, -rb.Unit
	k.part(ctx, name, CFrame.fromMatrix(V3(r.X, (y0 + y1) / 2, r.Z) + ra / 2 + rb / 2, yv:Cross(zv), yv), V3(y1 - y0, ra.Magnitude, rb.Magnitude), color, k.with(opts, "shape", "Wedge"))
end

--- Sonnenstrahl mit Grat (eine Hälfte hell, eine dunkel): Mitte (cx, cz), Winkel a, Radius r0 bis r1, halbe Breite w.
local function sunRay(k: any, ctx: any, name: string, cx: number, cz: number, a: number, r0: number, r1: number, w: number, y0: number, y1: number, light: Color3, dark: Color3)
	local d, n = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
	local c = V3(cx, 0, cz)
	local base, tip = c + d * r0, c + d * r1
	flatTri(k, ctx, name, base, tip, base + n * w, y0, y1, light, MATTE)
	flatTri(k, ctx, name, base, tip, base - n * w, y0, y1, dark, MATTE)
end

--[[
	Wasserrinne als Lichtlinie: Goldkante, Leuchtband, heller Kern. pts = { { x, z }, ... }, w = Breite des Wassers,
	y = Höhe der Oberkante der Goldkante (Leuchtband +0.05, Kern +0.1).
]]
local function channel(k: any, ctx: any, pts: { { number } }, w: number, y: number, t: number, core: number?)
	local strip = k.M.Util.strip
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		strip(ctx, "UpChannelCurb", a[1], a[2], b[1], b[2], 0, w + 1.7, y - 0.3, y, SUN, w * 0.9, MATTE)
		strip(ctx, "UpChannelGlow", a[1], a[2], b[1], b[2], 0, w, y - 0.3, y + 0.05, aqua(t), w * 0.5, NEON)
		strip(ctx, "UpChannelCore", a[1], a[2], b[1], b[2], 0, w * 0.32, y - 0.3, y + 0.1, aqua(core or t + 0.35), w * 0.16, NEON)
	end
end

--- Flamme aus gedrehten Klötzen in einer Goldschale. y = Unterkante, s = Radius der Schale.
local function fireBowl(k: any, ctx: any, x: number, y: number, z: number, s: number)
	k.disc(ctx, "UpBowlFoot", x, z, s * 1.1, y, y + s * 0.5, GOLDD)
	k.disc(ctx, "UpBowl", x, z, s * 1.7, y + s * 0.4, y + s * 0.8, GOLDD)
	k.disc(ctx, "UpBowlRim", x, z, s * 2.2, y + s * 0.75, y + s * 1.15, GOLD)
	k.disc(ctx, "UpBowlEmber", x, z, s * 1.8, y + s * 1.1, y + s * 1.22, hex("#a8380a"), NEON)
	local c = CF(x, y + s * 1.2, z)
	k.part(ctx, "UpFlame", c * CF(0, 0.35 * s, 0) * ANG(rad(35), rad(45), 0), V3(1.05, 1.05, 1.05) * s, hex("#c2440b"), NEON)
	k.part(ctx, "UpFlame", c * CF(0.12 * s, 1.1 * s, 0) * ANG(rad(50), rad(20), rad(20)), V3(0.78, 0.78, 0.78) * s, hex("#ec6616"), NEON)
	k.part(ctx, "UpFlame", c * CF(-0.1 * s, 1.8 * s, 0.05 * s) * ANG(rad(40), rad(60), rad(10)), V3(0.45, 0.45, 0.45) * s, hex("#ffb338"), NEON)
end

--- Goldkuppel: Trommel mit Leuchtfenstern, Halbkugel, Spitze. y = Unterkante Trommel, r = Radius der Kuppel.
local function dome(k: any, ctx: any, x: number, y: number, z: number, r: number, windows: boolean)
	k.disc(ctx, "UpDomeBase", x, z, r * 2.5, y, y + r * 0.22, GOLD)
	k.disc(ctx, "UpDomeDrum", x, z, r * 2.02, y + r * 0.2, y + r * 1.02, IVORY, MATTE)
	k.disc(ctx, "UpDomeRing", x, z, r * 2.26, y + r * 0.9, y + r * 1.12, GOLDD)
	k.part(ctx, "UpDome", CF(x, y + r * 1.06, z), V3(r * 2, r * 2, r * 2), SUN, { shape = "Ball", material = "Plaster" })
	if windows then
		for i = 0, 7 do
			local a = i / 8 * TAU
			k.part(ctx, "UpDomeWindow", CF(x + math.cos(a) * r, y + r * 0.55, z + math.sin(a) * r) * ANG(0, -a, 0), V3(0.3, r * 0.42, r * 0.26), aqua(0.55), NEON)
		end
	end
	k.disc(ctx, "UpDomeTip", x, z, r * 0.46, y + r * 1.98, y + r * 2.16, TEAL)
	k.pyramid(ctx, "UpDomeSpire", CF(x, y + r * 2.16, z), r * 0.34, r * 0.8, GOLD)
end

--- Obelisk: zwei Stufen, Schaft in vier schmaler werdenden Stücken, Leuchtschrift an allen Seiten, Goldspitze.
local function obelisk(k: any, ctx: any, x: number, y: number, z: number, h: number)
	local w = h * 0.12
	local function box(name: string, hw: number, y0: number, y1: number, c: Color3, o: any?)
		k.rect(ctx, name, x - hw, x + hw, z - hw, z + hw, y0, y1, c, o)
	end
	box("UpObeliskStep", w * 1.25, y, y + h * 0.035, SAND, MATTE_SOLID)
	box("UpObeliskStep", w * 0.98, y + h * 0.035, y + h * 0.085, IVORY, MATTE_SOLID)
	box("UpObeliskBand", w * 0.72, y + h * 0.085, y + h * 0.115, GOLD, MATTE)
	local y0 = y + h * 0.115
	local seg = h * 0.19
	for i = 0, 3 do
		local hw = w * (0.6 - i * 0.055)
		box("UpObeliskShaft", hw, y0 + i * seg, y0 + (i + 1) * seg, if i % 2 == 0 then IVORY else CREAM, MATTE_SOLID)
		for q = 0, 3 do
			local cf = CF(x, y0 + (i + 0.5) * seg, z) * ANG(0, q * math.pi / 2, 0) * CF(0, 0, -hw - 0.02)
			k.part(ctx, "UpObeliskGlyph", cf * CF(0, 0, 0), V3(w * 0.14, seg * 0.72, 0.24), aqua(0.5), NEON)
			local side = if (i + q) % 2 == 0 then 1 else -1
			k.part(ctx, "UpObeliskGlyph", cf * CF(side * w * 0.2, seg * 0.2, 0), V3(w * 0.28, seg * 0.1, 0.2), aqua(0.5), NEON)
			k.part(ctx, "UpObeliskGlyph", cf * CF(-side * w * 0.2, -seg * 0.16, 0), V3(w * 0.28, seg * 0.1, 0.2), aqua(0.5), NEON)
		end
	end
	local top = y0 + 4 * seg
	box("UpObeliskBand", w * 0.52, top, top + h * 0.03, GOLDD, MATTE)
	k.pyramid(ctx, "UpObeliskTip", CF(x, top + h * 0.03, z), w * 0.9, h * 0.095, GOLD)
end

local PINK = { hex("#FF5FA2"), hex("#FFD7EA"), hex("#FFC531"), hex("#E0398A") }
--- Dichter Busch aus Klötzen mit Blüten. y = Boden, s = Breite.
local function bush(k: any, ctx: any, rng: any, x: number, y: number, z: number, s: number, flowers: number)
	local tones = { JUNGLE, LEAF, hex("#3FA24A"), hex("#86CF52") }
	k.part(ctx, "UpBush", CF(x, y + s * 0.3, z) * ANG(0, k.range(rng, 0, 1.5), 0), V3(s, s * 0.62, s), JUNGLE, LEAF_OPTS)
	k.part(ctx, "UpBush", CF(x, y + s * 0.66, z) * ANG(0, k.range(rng, 0, 1.5), 0), V3(s * 0.66, s * 0.5, s * 0.66), tones[3], LEAF_OPTS)
	for i = 1, 4 do
		local a = i / 4 * TAU + k.range(rng, -0.3, 0.3)
		local q = s * k.range(rng, 0.42, 0.56)
		k.part(ctx, "UpBush", CF(x + math.cos(a) * s * 0.42, y + s * k.range(rng, 0.24, 0.5), z + math.sin(a) * s * 0.42) * ANG(0, k.range(rng, 0, 1.5), 0), V3(q, q * 0.8, q), tones[i % 2 * 2 + 2], LEAF_OPTS)
	end
	for i = 1, flowers do
		local a = i / flowers * TAU + k.range(rng, -0.4, 0.4)
		local r = s * k.range(rng, 0.3, 0.6)
		local q = s * 0.17
		local p = CF(x + math.cos(a) * r, y + s * (1.12 - r / s), z + math.sin(a) * r) * ANG(k.range(rng, -0.3, 0.3), a, k.range(rng, -0.3, 0.3))
		k.part(ctx, "UpBlossom", p, V3(q, q * 0.6, q), PINK[i % #PINK + 1])
		k.part(ctx, "UpBlossom", p * ANG(0, rad(45), 0) * CF(0, q * 0.2, 0), V3(q * 0.75, q * 0.55, q * 0.75), if i % 4 == 2 then GOLDD else GOLD)
	end
end

--- Hängende Ranke aus versetzten, gedrehten Blattpaketen. p = Oberkante, out = Richtung von der Wand weg, w = Breite oben.
local function strand(k: any, ctx: any, p: Vector3, out: Vector3, w: number, L: number, seed: number, blossom: boolean)
	local tangent = V3(-out.Z, 0, out.X)
	local n = math.max(2, math.floor(L / 2.1 + 0.5))
	local l = L / n
	for j = 1, n do
		local t = (j - 1) / n
		local side = if (j + seed) % 2 == 0 then 1 else -1
		local ww = w * (1 - t * 0.55) * (if (j + seed) % 3 == 0 then 1.2 else 1)
		local at = p + V3(0, -(j - 0.5) * l, 0) + tangent * side * w * 0.16 + out * (0.45 + (j % 2) * 0.22)
		local q = (j + seed * 2) % 4
		k.part(ctx, "UpHang", CFrame.lookAt(at, at + out) * ANG(0, side * rad(24), side * rad(7)), V3(ww, l * 1.22, ww * 0.62), if q == 0 then LEAF elseif q == 1 then JUNGLE elseif q == 2 then hex("#3FA24A") else hex("#78C84A"), LEAF_OPTS)
		if blossom and j % 3 == 2 then
			local b = at + out * ww * 0.45 + tangent * -side * ww * 0.3
			k.part(ctx, "UpBlossom", CFrame.lookAt(b, b + out) * ANG(0.3, 0.3, rad(45)), V3(0.8, 0.8, 0.5), PINK[(j + seed) % #PINK + 1])
		end
	end
end

--- Hängender Garten: Trog an der Wand mit Büschen und Ranken. cf = Wandfläche, lokal -Z zeigt in den Raum, w = Breite.
local function hangingGarden(k: any, ctx: any, rng: any, cf: CFrame, w: number, drop: number)
	k.part(ctx, "UpTrough", cf * CF(0, 0, -2.2), V3(w, 3, 4.4), IVORY, MATTE)
	k.part(ctx, "UpTroughTrim", cf * CF(0, 1.6, -2.3), V3(w + 0.8, 0.8, 5), GOLD, MATTE)
	k.part(ctx, "UpTroughFoot", cf * CF(0, -1.9, -1.6), V3(w * 0.86, 0.9, 3.2), GOLDD, MATTE)
	local n = math.floor(w / 3.6)
	for i = 1, n do
		local p = cf * CF((i - 0.5) / n * w - w / 2, 1.9, -2.2 + (i % 2) * 0.5)
		bush(k, ctx, rng, p.X, p.Y, p.Z, k.range(rng, 3.4, 4.8), 2)
	end
	local m = math.floor(w / 2.4)
	for i = 1, m do
		local x = (i - 0.5) / m * w - w / 2
		local L = drop * (0.45 + 0.55 * math.abs(math.sin(i * 2.1)))
		strand(k, ctx, (cf * CF(x, 1.9, -4.6)).Position, cf.LookVector, 2.5, L, i, i % 2 == 0)
	end
end

local function haze(p: BasePart, name: string, size: number, life: number, speed: number, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(WHITE, hex("#CFF7FF"))
	e.Size = NumberSequence.new(size * 0.6, size)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Rate = rate
	e.Parent = p
end

--- Goldstaub in der Luft (ein Emitter je Region).
local function motes(p: BasePart, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "UpMotes"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(hex("#FFF0B0"), hex("#7CF0E2"))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 0) })
	e.LightEmission = 1
	e.Rate = rate
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(1.5, 3.5)
	e.SpreadAngle = Vector2.new(30, 30)
	e.Parent = p
end

--- Wasserfall über die Inselkante: p = Mitte der Oberkante, out = Richtung nach aussen, w = Breite, len = Fallhöhe.
local function edgeFall(k: any, ctx: any, p: Vector3, out: Vector3, w: number, len: number)
	local c = CFrame.lookAt(p, p + out)
	local segs = 5
	for i = 0, segs - 1 do
		local t = i / (segs - 1)
		local l = len / segs
		local y = -(i + 0.5) * l + 0.4
		local ww = w * (1 + t * 0.22)
		k.part(ctx, "UpEdgeFall", c * CF(0, y, -0.8 - i * 0.12), V3(ww, l, 1.6), aqua(0.5 + t * 0.2), { transparency = 0.12 + t * 0.7 })
		for j = -1, 1 do
			k.part(ctx, "UpEdgeFallCore", c * CF(j * ww * 0.31, y - (j % 2) * 3, -1.75 - i * 0.12), V3(ww * (0.12 - t * 0.04), l * 0.92, 0.5), aqua(0.82), { material = "Neon", transparency = 0.1 + t * 0.75 })
		end
	end
	k.part(ctx, "UpEdgeFallLip", c * CF(0, 0.3, -0.6), V3(w, 0.8, 2.2), aqua(0.85), NEON)
	for _, s in { -1, 1 } do
		k.part(ctx, "UpEdgeGate", c * CF(s * (w / 2 + 1.6), 3.4, 0.4), V3(3.2, 8, 3.6), IVORY, MATTE)
		k.part(ctx, "UpEdgeGateCap", c * CF(s * (w / 2 + 1.6), 7.8, 0.4), V3(4, 0.9, 4.4), GOLD, MATTE)
		k.part(ctx, "UpEdgeGateOrb", c * CF(s * (w / 2 + 1.6), 9.6, 0.4), V3(2.6, 2.6, 2.6), GLOW, { shape = "Ball", material = "Neon" })
	end
	haze(k.part(ctx, "UpEdgeFallMist", c * CF(0, -len * 0.82, -2), V3(w, 2, 4), WHITE, { transparency = 1 }), "UpFallMist", 14, 4, 5, 4)
end

--- Drachenkopf als Wasserspeier: cf an der Wandfläche, Blick nach lokal -Z. Länge etwa 10 * s.
local function dragonHead(k: any, ctx: any, cf: CFrame, s: number)
	local function p(name: string, lcf: CFrame, size: Vector3, color: Color3, opts: any?)
		return k.part(ctx, name, cf * (CF(lcf.Position * s) * lcf.Rotation), size * s, color, opts)
	end
	plate(k, ctx, "UpHeadCollar", cf * CF(0, 0, -0.3 * s), 8.4 * s, 0.9 * s, GOLD)
	plate(k, ctx, "UpHeadCollar", cf * CF(0, 0, -0.7 * s), 6.8 * s, 0.9 * s, TEALD)
	p("UpHeadNeck", CF(0, 0.2, -2.2), V3(3.6, 3.8, 3), TEALD)
	p("UpHeadSkull", CF(0, 0.7, -4.6), V3(4.6, 3.6, 4), TEAL)
	p("UpHeadSnout", CF(0, 0.35, -8), V3(3.2, 1.7, 4), TEAL)
	p("UpHeadJaw", CF(0, -1.7, -6.8) * ANG(rad(14), 0, 0), V3(2.8, 0.9, 4.8), TEALD)
	for _, sx in { -1, 1 } do
		p("UpHeadHorn", CF(sx * 1.7, 3.5, -3.1) * ANG(rad(38), 0, sx * rad(-14)), V3(1, 3.8, 1.1), GOLD)
		p("UpHeadBrow", CF(sx * 1.6, 2.5, -6.1) * ANG(rad(-14), 0, sx * rad(-10)), V3(1.5, 0.7, 2.4), GOLDD)
		p("UpHeadEye", CF(sx * 2.2, 1.35, -5.9), V3(0.7, 1, 1.1), hex("#FFF27A"), NEON)
	end
end

---------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------

--- Lichtlinie auf dem Platz: Höhen passen zu Weg (0.1) und Sonnen-Mosaik (0.2).
local function lobbyChannel(k: any, ctx: any, pts: { { number } }, w: number)
	channel(k, ctx, pts, w, 0.18, 0.5)
end

local function lobbyFloor(k: any, ctx: any)
	for i = 0, 7 do
		for j = 0, 3 do
			if (i + j) % 2 == 0 then
				local x0, z0 = -76 + i * 19, -57 + j * 19
				local cx, cz = x0 + 9.5, z0 + 9.5
				if math.sqrt(cx * cx + cz * cz) > 30 then
					k.rect(ctx, "UpTile", x0 + 1, x0 + 18, z0 + 1, z0 + 18, -0.2, 0.05, hex("#EDD5A2"), STONE)
				end
			end
		end
	end
	-- Wege: Nord (Eier), Süd (Glas), West (Park), Ost (Fusion), an beiden Kanten eine Lichtlinie
	local strip = k.M.Util.strip
	for _, p in { { 0, -36, 0, -78, 8.2 }, { 0, 36, 0, 47.5, 6.4 }, { -36, -1, -93, -1, 7 }, { 36, 0, 60, 0, 7 } } do
		local hw = p[5]
		strip(ctx, "UpPath", p[1], p[2], p[3], p[4], 0, hw * 2, -0.2, 0.1, MARBLE, 0, MATTE)
		local dx, dz = p[3] - p[1], p[4] - p[2]
		local len = math.sqrt(dx * dx + dz * dz)
		local nx, nz = dz / len, -dx / len
		for _, s in { -1, 1 } do
			lobbyChannel(k, ctx, { { p[1] + nx * hw * s, p[2] + nz * hw * s }, { p[3] + nx * hw * s, p[4] + nz * hw * s } }, 1.2)
		end
		local n = math.max(1, math.floor((len - 6) / 9.5))
		for i = 1, n do
			local t = (6 + (i - 0.5) / n * (len - 6)) / len
			lozenge(k, ctx, p[1] + dx * t, p[2] + dz * t, 5, 5, 0, 0.15, GOLD)
			lozenge(k, ctx, p[1] + dx * t, p[2] + dz * t, 3.7, 3.7, 0, 0.2, if i % 2 == 0 then TEAL else LAPIS)
		end
	end
	-- Sonnen-Mosaik um das Portal: Goldrand, Lapis, Lichtring, Sonne mit 24 Strahlen
	k.disc(ctx, "UpMedallion", 0, 0, 85, -0.2, 0.15, GOLD, MATTE)
	k.disc(ctx, "UpMedallion", 0, 0, 82.4, -0.2, 0.2, LAPIS, MATTE)
	k.disc(ctx, "UpMedallionGlow", 0, 0, 77.4, -0.2, 0.25, aqua(0.5), NEON)
	k.disc(ctx, "UpMedallionGlow", 0, 0, 76, -0.2, 0.3, aqua(0.85), NEON)
	k.disc(ctx, "UpMedallionGlow", 0, 0, 75.2, -0.2, 0.33, aqua(0.5), NEON)
	k.disc(ctx, "UpMedallion", 0, 0, 73.8, -0.2, 0.36, LAPIS, MATTE)
	for i = 0, 23 do
		local a = (i + 0.5) / 24 * TAU
		if i % 2 == 0 then
			sunRay(k, ctx, "UpRay", 0, 0, a, 17, 35.5, 2.35, 0.1, 0.42, SUN, SUN2)
		else
			sunRay(k, ctx, "UpRay", 0, 0, a, 17, 29, 2.15, 0.1, 0.42, MARBLE, CREAM)
		end
	end
	k.disc(ctx, "UpMedallion", 0, 0, 36, -0.2, 0.46, GOLD, MATTE)
	-- vom Lichtring zu den beiden Brunnen
	for _, sx in { -1, 1 } do
		lobbyChannel(k, ctx, { { sx * 30.6, -22.4 }, { sx * 53, -38.9 } }, 1.8)
	end
	-- Rand-Band an der Mauer
	for _, b in { { -84.5, -56, -84.5, -10 }, { -84.5, 8, -84.5, 28 }, { 84.5, -56, 84.5, -31 }, { -84.5, 29.5, -60.5, 53.5 }, { 84.5, 29.5, 60.5, 53.5 } } do
		strip(ctx, "UpBorder", b[1], b[2], b[3], b[4], 0, 3, -0.2, 0.08, GOLD, 0, MATTE)
		strip(ctx, "UpBorder", b[1], b[2], b[3], b[4], 0, 2, -0.2, 0.13, LAPIS, 0, MATTE)
	end
end

--- Himmelsquelle: zwei Wasserläufe vom Tempel-Tor über alle Stufen bis in die Lichtlinien des Nordwegs.
local function tribuneSpring(k: any, ctx: any)
	for _, sx in { -1, 1 } do
		local x = sx * 8.2
		local z = -174.5
		for _, s in { { 35, -147.9 }, { 24, -120.9 }, { 15, -97.9 }, { 7, -79 } } do
			local top, face = s[1], s[2]
			k.rect(ctx, "UpSpringCurb", x - 1.5, x + 1.5, z, face + 0.2, top - 0.2, top + 0.2, GOLD, MATTE)
			k.rect(ctx, "UpSpringGlow", x - 0.85, x + 0.85, z, face + 0.35, top - 0.2, top + 0.26, aqua(0.5), NEON)
			k.rect(ctx, "UpSpringCore", x - 0.28, x + 0.28, z, face + 0.5, top - 0.2, top + 0.32, aqua(0.85), NEON)
			local low = if top == 35 then 24 elseif top == 24 then 15 elseif top == 15 then 7 else 0
			k.rect(ctx, "UpSpringFall", x - 0.85, x + 0.85, face - 0.4, face + 0.5, low + 0.2, top + 0.26, aqua(0.5), NEON)
			k.rect(ctx, "UpSpringFallCore", x - 0.28, x + 0.28, face - 0.4, face + 0.65, low + 0.2, top + 0.32, aqua(0.85), NEON)
			k.disc(ctx, "UpSpringFoam", x, face + 1.1, 2.6, low + 0.1, low + 0.38, aqua(0.92), NEON)
			z = face + 0.6
		end
	end
end

local function lobbyWalls(k: any, ctx: any, env: any)
	local plaza = env.folder:FindFirstChild("Plaza")
	if plaza then
		for _, w in plaza:GetChildren() do
			if w.Name == "PlazaWall" and w:IsA("BasePart") then
				local cf = ctx.origin:ToObjectSpace(w.CFrame)
				k.part(ctx, "UpWallCap", cf * CF(0, w.Size.Y / 2 + 0.3, 0), V3(w.Size.X + 0.7, 0.7, w.Size.Z + 0.7), CREAM, STONE)
			end
		end
	end
	for i, p in { { -88.5, -58.5 }, { 88.5, -58.5 }, { 88.5, -31.5 }, { -88.5, -11 }, { -88.5, 9 }, { -88.5, 30 }, { 114.5, -31.5 }, { 114.5, 31.5 } } do
		local x, z = p[1], p[2]
		k.rect(ctx, "UpPost", x - 2.4, x + 2.4, z - 2.4, z + 2.4, -0.5, 6.2, SAND, STONE_SOLID)
		k.rect(ctx, "UpPostCap", x - 2.8, x + 2.8, z - 2.8, z + 2.8, 6.2, 7, GOLD)
		if i % 2 == 1 then
			fireBowl(k, ctx, x, 7, z, 1.9)
		else
			k.part(ctx, "UpPostOrb", CF(x, 8.5, z), V3(3, 3, 3), GLOW, { shape = "Ball", material = "Neon" })
		end
	end
end

local function fountain(k: any, ctx: any, x: number, z: number, yaw: number)
	k.disc(ctx, "UpBasin", x, z, 17, -0.3, 1.5, SAND, STONE_SOLID)
	k.disc(ctx, "UpBasinWater", x, z, 15.4, 1, 1.75, WATER, { transparency = 0.1 })
	local n = 10
	for i = 1, n do
		local a = i / n * TAU
		k.part(ctx, "UpBasinRim", CF(x + math.cos(a) * 8, 1.2, z + math.sin(a) * 8) * ANG(0, -a, 0), V3(1.8, 2.6, 2 * 8.9 * math.tan(math.pi / n)), if i % 2 == 0 then CREAM else SAND, STONE_SOLID)
	end
	k.disc(ctx, "UpFountainStem", x, z, 5, 1.5, 5.4, SAND, STONE_SOLID)
	k.disc(ctx, "UpFountainStemBand", x, z, 5.6, 4.2, 5, GOLD)
	k.disc(ctx, "UpFountainBowl", x, z, 10.4, 5.4, 6.4, CREAM, STONE)
	local w = k.disc(ctx, "UpFountainBowlWater", x, z, 9.2, 5.9, 6.6, WATER, { transparency = 0.1 })
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		k.part(ctx, "UpFountainFall", CF(x + math.cos(a) * 5.4, 4, z + math.sin(a) * 5.4) * ANG(0, -a, 0), V3(0.5, 5.2, 2.2), aqua(0.5), NEON)
		k.part(ctx, "UpFountainFallCore", CF(x + math.cos(a) * 5.55, 4.02, z + math.sin(a) * 5.55) * ANG(0, -a, 0), V3(0.5, 5.1, 0.7), aqua(0.85), NEON)
	end
	k.dragonStatue(ctx, CF(x, 6.4, z) * ANG(0, yaw, 0), 0.46, GOLD, GLOW, CREAM)
	k.light(w, GLOW, 20, 0.9)
end

local function lobbyWater(k: any, ctx: any)
	local strip = k.M.Util.strip
	-- Brunnen, Rinne im Platz, unter der Mauer durch, Bach über die Wiese bis zum bestehenden Wasserfall
	for _, r in {
		{ fx = 60, run = { { 68.5, -44, 87, -44, 0 }, { 90, -44, 115, -45, -0.5 } } },
		{ fx = -60, run = { { -68.5, -44, -87, -44, 0 }, { -90, -44, -113.5, -30, -0.5 } } },
	} do
		local sx = math.sign(r.fx)
		fountain(k, ctx, r.fx, -44, sx * rad(126))
		for _, s in r.run do
			strip(ctx, "UpRunnel", s[1], s[2], s[3], s[4], 0, 3.4, s[5] - 0.4, s[5] + 0.2, aqua(0.4), 0.6, NEON)
			strip(ctx, "UpRunnelCore", s[1], s[2], s[3], s[4], 0, 0.9, s[5] - 0.4, s[5] + 0.26, aqua(0.8), 0.2, NEON)
			for _, o in { -1, 1 } do
				strip(ctx, "UpRunnelRim", s[1], s[2], s[3], s[4], o * 2.2, 1, s[5] - 0.4, s[5] + 0.34, SAND, 0, STONE)
			end
		end
		k.rect(ctx, "UpGrate", math.min(sx * 86.8, sx * 90.2), math.max(sx * 86.8, sx * 90.2), -46, -42, 0.2, 2.6, TEALD)
	end
end

--- Tempel-Tor um das besondere Ei in der Mitte der obersten Stufe.
local function templeGate(k: any, ctx: any)
	local y0 = 35
	k.rect(ctx, "UpGateBack", -13, 13, -180.8, -180.35, y0, 74, TEALD)
	plate(k, ctx, "UpGateSun", CF(0, 52, -179.3), 12.5, 0.6, TEAL)
	plate(k, ctx, "UpGateSun", CF(0, 52, -179), 8, 0.6, GLOW, NEON)
	for _, sx in { -1, 1 } do
		local function pyl(hw: number, hd: number, a: number, b: number, c: Color3, o: any?)
			k.rect(ctx, "UpGatePylon", sx * 16.5 - hw, sx * 16.5 + hw, -179 - hd, -179 + hd, a, b, c, o)
		end
		pyl(4.4, 4, y0, y0 + 4, SAND, STONE_SOLID)
		pyl(3.5, 3.2, y0 + 4, 70, CREAM, STONE_SOLID)
		pyl(3.8, 3.5, 44, 45.4, GOLD)
		pyl(3.8, 3.5, 61, 62.4, GOLD)
		pyl(4.4, 4, 70, 72, GOLD)
		k.part(ctx, "UpGateInlay", CF(sx * 16.5, 53.2, -175.7), V3(3, 12.5, 0.5), TEAL)
		k.part(ctx, "UpGateGem", CF(sx * 16.5, 53.2, -175.3) * ANG(0, 0, rad(45)), V3(2.2, 2.2, 0.6), GLOW, NEON)
		dragonHead(k, ctx, CF(sx * 16.5, 76.5, -174.6) * ANG(0, math.pi, 0), 0.85)
	end
	k.rect(ctx, "UpGateLintel", -23, 23, -184, -174.5, 72, 80, CREAM, STONE)
	k.rect(ctx, "UpGateFrieze", -11, 11, -174.6, -174.2, 73.6, 78.4, TEAL)
	for i = -1, 1 do
		k.part(ctx, "UpGateGem", CF(i * 7, 76, -174) * ANG(0, 0, rad(45)), V3(2.4, 2.4, 0.5), GOLD)
	end
	k.rect(ctx, "UpGateTrim", -24, 24, -184.6, -173.9, 80, 81.2, GOLD)
	k.rect(ctx, "UpGateStep", -17, 17, -183.5, -175.5, 81.2, 86, SAND, STONE)
	k.rect(ctx, "UpGateStepTrim", -17.6, 17.6, -184, -175, 86, 87, TEAL)
	-- Sonnen-Krone
	local c = CF(0, 94, -179.5)
	local disc = plate(k, ctx, "UpCrownSun", c, 17, 1.6, GOLD)
	plate(k, ctx, "UpCrownSun", c, 13.4, 2.2, TEAL)
	plate(k, ctx, "UpCrownSun", c, 7.4, 2.8, GLOW, NEON)
	for i = 0, 8 do
		local a = rad(-10 + i * 25)
		local long = i % 2 == 0
		k.part(ctx, "UpCrownRay", c * ANG(0, 0, a) * CF(if long then 11.4 else 10.2, 0, 0), V3(if long then 6 else 3.6, 1.7, 1), if long then GOLD else GOLDD)
	end
	k.light(disc, GLOW, 40, 1)
end

local function lobbyTribune(k: any, ctx: any, env: any)
	local t = env.folder:FindFirstChild("Tribune")
	if t == nil then
		return
	end
	for _, w in t:GetChildren() do
		if not w:IsA("BasePart") then
			continue
		end
		local cf = ctx.origin:ToObjectSpace(w.CFrame)
		local s = w.Size
		if w.Name == "TribuneBackWall" then
			if math.abs(cf.Position.X) > 16 then
				k.part(ctx, "UpFrieze", cf * CF(0, s.Y / 2 - 1.5, s.Z / 2 + 0.3), V3(s.X, 2.8, 0.8), IVORY)
				k.part(ctx, "UpFriezeGem", cf * CF(0, s.Y / 2 - 1.5, s.Z / 2 + 0.6) * ANG(0, 0, rad(45)), V3(1.6, 1.6, 0.6), GOLD)
			end
		elseif w.Name == "TribuneSide" then
			k.part(ctx, "UpSideCap", cf * CF(0, s.Y / 2 + 0.4, 0), V3(s.X + 0.8, 0.8, s.Z + 0.8), GOLD)
			-- Feuerschale auf dem vorderen Ende jeder Wange
			local p = cf * CF(0, s.Y / 2 + 0.8, s.Z / 2 - 3.2)
			fireBowl(k, ctx, p.X, p.Y, p.Z, 1.9)
		end
	end
	-- Kuppel-Pavillons an beiden Enden der Rückwand
	for _, sx in { -1, 1 } do
		local x, z = sx * 137.5, -134
		k.disc(ctx, "UpPavilionBase", x, z, 19, 36, 38.2, GOLD, MATTE)
		k.disc(ctx, "UpPavilionDrum", x, z, 17.6, 0, 36.4, SAND, MATTE_SOLID)
		for _, y in { 12, 30 } do
			k.disc(ctx, "UpPavilionBand", x, z, 18.2, y, y + 2, TEAL, MATTE)
		end
		for i = 0, 5 do
			local a = i / 6 * TAU
			k.disc(ctx, "UpPavilionColumn", x + math.cos(a) * 7, z + math.sin(a) * 7, 2.2, 38.2, 54, IVORY, MATTE)
		end
		k.part(ctx, "UpPavilionLight", CF(x, 46, z) * ANG(rad(45), 0, rad(35)), V3(4.4, 4.4, 4.4), aqua(0.6), NEON)
		dome(k, ctx, x, 54, z, 7.8, false)
	end
end

local function planter(k: any, ctx: any, env: any, x: number, z: number)
	k.rect(ctx, "UpPlanter", x - 4.5, x + 4.5, z - 4.5, z + 4.5, -0.3, 2.6, IVORY, MATTE_SOLID)
	k.rect(ctx, "UpPlanterBand", x - 4.65, x + 4.65, z - 4.65, z + 4.65, 0.9, 1.5, LAPIS, MATTE)
	k.rect(ctx, "UpPlanterTrim", x - 4.9, x + 4.9, z - 4.9, z + 4.9, 2.6, 3.3, GOLD, MATTE)
	k.rect(ctx, "UpPlanterSoil", x - 4, x + 4, z - 4, z + 4, 3, 3.5, JUNGLE, LEAF_OPTS)
	bush(k, ctx, env.rng, x, 3.3, z, 5.4, 6)
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		bush(k, ctx, env.rng, x + math.cos(a) * 3.7, 3.2, z + math.sin(a) * 3.7, 2.7, 3)
	end
	-- Ranken über den Rand
	for i = 0, 7 do
		local side = math.floor(i / 2) * math.pi / 2
		local L = 1.4 + (i * 7 % 5) * 0.25
		k.part(ctx, "UpHang", CF(x, 3.5 - L / 2, z) * ANG(0, side, 0) * CF((i % 2) * 4.6 - 2.3, 0, -5.1), V3(1.3, L, 0.5), if i % 3 == 0 then LEAF else JUNGLE, LEAF_OPTS)
	end
end

local function standard(k: any, ctx: any, x: number, z: number)
	k.rect(ctx, "UpStandardFoot", x - 1.6, x + 1.6, z - 1.6, z + 1.6, -0.2, 1.6, SAND, STONE_SOLID)
	k.disc(ctx, "UpStandardPole", x, z, 0.9, 1.6, 25, WARM, { material = "Wood" })
	k.part(ctx, "UpStandardTop", CF(x, 26, z) * ANG(rad(45), 0, rad(45)), V3(1.8, 1.8, 1.8), GOLD)
	k.rect(ctx, "UpStandardBar", x - 3.8, x + 3.8, z - 0.3, z + 0.9, 23, 23.8, GOLD)
	k.rect(ctx, "UpStandardCloth", x - 3.1, x + 3.1, z + 0.55, z + 0.85, 10.5, 23, hex("#2BC0B2"), { material = "Fabric" })
	k.rect(ctx, "UpStandardHem", x - 3.2, x + 3.2, z + 0.5, z + 0.95, 10.5, 11.7, GOLD, { material = "Fabric" })
	k.part(ctx, "UpStandardEmblem", CF(x, 17.6, z + 0.9) * ANG(0, 0, rad(45)), V3(3, 3, 0.3), GOLD)
	k.part(ctx, "UpStandardEmblem", CF(x, 17.6, z + 1.05) * ANG(0, 0, rad(45)), V3(1.5, 1.5, 0.3), TEALD)
end

function World.lobby(k: any, ctx: any, env: any)
	recolor(env.folder, "Plaza", {
		Plaza = hex("#FBE8C0"), Forecourt = hex("#FBE8C0"), ParkNook = hex("#FBE8C0"), FuserNook = hex("#FBE8C0"),
		PlazaWall = hex("#D2AE73"), PlazaLine = hex("#C7A468"),
	})
	recolor(env.folder, "Tribune", { TribuneBackWall = WALL, TribuneBackCap = CREAM, TribuneSide = hex("#CDA769") })
	recolor(env.folder, "Deco", { Stream = WATER, Waterfall = WATER })
	recolor(env.folder, "Glass", { GlassPost = CREAM, GlassSill = SAND })
	local tribune = env.folder:FindFirstChild("Tribune")
	if tribune then
		for _, d in tribune:GetChildren() do
			if d.Name == "TribuneTier" and d:IsA("BasePart") then
				-- je höher die Stufe (Höhe 7, 15, 24, 35), desto heller
				d.Color = hex("#E6C68C"):Lerp(hex("#FFF1D0"), math.clamp((d.Size.Y - 7) / 28, 0, 1))
			end
		end
	end
	lobbyFloor(k, ctx)
	lobbyWalls(k, ctx, env)
	lobbyWater(k, ctx)
	templeGate(k, ctx)
	lobbyTribune(k, ctx, env)
	for _, s in { { -30, -61 }, { 30, -61 }, { -46, -55 }, { 46, -55 } } do
		standard(k, ctx, s[1], s[2])
	end
	planter(k, ctx, env, -78, -51)
	planter(k, ctx, env, 78, -51)
	planter(k, ctx, env, 72, 36)
	tribuneSpring(k, ctx)
	-- die beiden Wasserfälle an der Inselkante: breit, mit Wassertor
	local deco = env.folder:FindFirstChild("Deco")
	if deco then
		for _, w in deco:GetChildren() do
			if w.Name == "Waterfall" and w:IsA("BasePart") then
				local cf = ctx.origin:ToObjectSpace(w.CFrame)
				local out = cf.LookVector
				if out.X * cf.X < 0 then
					out = -out
				end
				edgeFall(k, ctx, V3(cf.X, 0, cf.Z) + out * 0.6, out, 11, 130)
			end
		end
	end
	motes(k.part(ctx, "UpMoteField", CF(0, 1.5, -15), V3(150, 0.2, 90), WHITE, { transparency = 1 }), 8)
end

---------------------------------------------------------------------------
-- Arena
---------------------------------------------------------------------------

local F = -40
local CZ = 224

local function arenaWalls(k: any, ctx: any, env: any)
	local Util = k.M.Util
	local K = k.arenaKit({ id = "Tempel" }, env.theme)
	local a = k.M.Blocks.sub(ctx, nil, CF(0, 0, k.M.Sky.arenaShift))
	for _, e in K.A.edges do
		-- Türkises Band mit Goldleisten, an den Toren (Ost/West) unterbrochen
		local spans = { { 0, e.length } }
		if e.name == "East" or e.name == "West" then
			local g = if e.name == "East" then 208 - e.a.z else e.a.z - 208
			spans = { { 0, g - 15.5 }, { g + 15.5, e.length } }
		end
		for _, s in spans do
			local mid, len = (s[1] + s[2]) / 2, s[2] - s[1]
			k.part(a, "UpWallFrieze", Util.edgeCf(e, mid, 7, -0.2), V3(len, 6, 0.8), TEAL)
			k.part(a, "UpWallFriezeEdge", Util.edgeCf(e, mid, 3.6, -0.5), V3(len, 0.9, 1.4), GOLD)
			k.part(a, "UpWallFriezeEdge", Util.edgeCf(e, mid, 10.4, -0.5), V3(len, 0.9, 1.4), GOLD)
			local n = math.max(1, math.floor(len / 42))
			for i = 1, n do
				k.part(a, "UpWallFriezeGem", Util.edgeCf(e, s[1] + (i - 0.5) / n * len, 7, -0.7) * ANG(0, 0, rad(45)), V3(2.8, 2.8, 0.6), CREAM)
			end
		end
	end
	-- Vorhandene Ranken sind gerade, flache Streifen: sie verschwinden in Wand- oder Bannerfarbe
	local deco, walls = env.folder:FindFirstChild("Deco"), env.folder:FindFirstChild("Walls")
	if deco and walls then
		local banners = {}
		for _, b in walls:GetChildren() do
			if b.Name == "Banner" and b:IsA("BasePart") then
				table.insert(banners, b)
			end
		end
		for _, v in deco:GetChildren() do
			if v.Name == "WallVine" and v:IsA("BasePart") then
				v.Color = WALL
				v.Material = Enum.Material.Sandstone
				for _, b in banners do
					local l = b.CFrame:PointToObjectSpace(v.Position)
					if math.abs(l.X) < b.Size.X / 2 + 0.5 and math.abs(l.Z) < 4 then
						v.Color = BANNER
						v.Material = Enum.Material.SmoothPlastic
					end
				end
			end
		end
	end
	-- Kuppeltürme an den acht Mauer-Ecken, darunter hängende Gärten
	for i, p in { { 90, 69 }, { 200, 139 }, { 200, 329 }, { 150, 379 }, { -90, 69 }, { -200, 139 }, { -200, 329 }, { -150, 379 } } do
		local d = (V3(0, 0, CZ) - V3(p[1], 0, p[2])).Unit
		local x, z = p[1] + d.X * 1.5, p[2] + d.Z * 1.5
		k.disc(ctx, "UpTowerFoot", x, z, 17, F - 0.5, F + 6, SAND, MATTE_SOLID)
		k.disc(ctx, "UpTowerShaft", x, z, 14, F + 6, 58, IVORY, MATTE_SOLID)
		k.disc(ctx, "UpTowerBand", x, z, 15, 3, 11, TEAL, MATTE)
		k.disc(ctx, "UpTowerBand", x, z, 15.6, 2.4, 3.8, GOLD, MATTE)
		k.disc(ctx, "UpTowerBand", x, z, 15.6, 10.2, 11.6, GOLD, MATTE)
		k.disc(ctx, "UpTowerBand", x, z, 15, F + 6, F + 8, GOLD, MATTE)
		k.disc(ctx, "UpTowerBalcony", x, z, 20, 57.5, 60.5, IVORY, MATTE)
		k.disc(ctx, "UpTowerBalconyRim", x, z, 20.8, 60.2, 61.6, GOLD, MATTE)
		dome(k, ctx, x, 61.5, z, 7.6, true)
		-- Leuchtschlitz zur Mitte hin
		k.part(ctx, "UpTowerSlit", CFrame.lookAt(V3(x, 34, z) + d * 6.95, V3(x, 34, z) + d * 20), V3(1.5, 26, 0.6), aqua(0.5), NEON)
		for j = -2, 2 do
			local out = (CFrame.lookAt(Vector3.zero, d) * ANG(0, rad(j * 34), 0)).LookVector
			local L = 7 + (j * 5 + i * 3) % 9
			local q = V3(x, 59.5, z) + out * 10
			strand(k, ctx, q + V3(0, 1, 0), out, 3.2, L, i + j + 4, true)
			k.part(ctx, "UpBlossom", CF(q + out * 0.9 + V3(0, 0.2, 0)) * ANG(0.6, j, 0.4), V3(1.5, 1.5, 1.5), PINK[(j + i) % #PINK + 1])
		end
	end
	-- Hängende Gärten in den freien Wandfeldern
	for i, g in { { 131, 95.1 }, { 200, 183 }, { 200, 312 }, { 100, 379 }, { -158.5, 112.6 }, { -200, 156 }, { -200, 281 }, { -100, 379 } } do
		local x, z = g[1], g[2]
		local best, dist = nil, math.huge
		for _, e in K.A.edges do
			local ax, az = e.a.x, e.a.z + k.M.Sky.arenaShift
			local s = math.clamp((x - ax) * e.dx + (z - az) * e.dz, 0, e.length)
			local m = (V3(ax + e.dx * s, 0, az + e.dz * s) - V3(x, 0, z)).Magnitude
			if m < dist then
				best, dist = { e, s }, m
			end
		end
		if best then
			local cf = CF(0, 0, k.M.Sky.arenaShift) * Util.edgeCf(best[1], best[2], 30, 0)
			hangingGarden(k, ctx, env.rng, cf, 19, if i % 2 == 0 then 21 else 17)
		end
	end
end

--- Grosses Drachen-Relief (Gold auf Türkis) unter der Glaswand.
local function relief(k: any, ctx: any)
	local cy = -20
	local z0 = 71.5
	k.rect(ctx, "UpReliefPlate", -37, 37, z0, z0 + 1, cy - 17, cy + 17, TEALD)
	for _, s in { -1, 1 } do
		k.rect(ctx, "UpReliefFrame", -38.5, 38.5, z0, z0 + 2.2, cy + s * 17 - 0.9, cy + s * 17 + 0.9, GOLD)
		k.rect(ctx, "UpReliefFrame", s * 37.5 - 1, s * 37.5 + 1, z0, z0 + 2, cy - 17, cy + 17, GOLD)
	end
	-- Rahmen: lokal x = rechts, y = aus der Wand heraus, z = nach unten
	local r = k.M.Blocks.sub(ctx, nil, CF(0, cy, z0 + 1) * ANG(math.pi / 2, 0, 0))
	local function P(x: number, y: number): Vector3
		return V3(x, 0, -y)
	end
	k.disc(r, "UpReliefHalo", 0, 0, 31, -0.2, 0.3, GOLDD)
	k.disc(r, "UpReliefHalo", 0, 0, 28, -0.2, 0.5, TEAL)
	for _, s in { -1, 1 } do
		-- Flügel: Haut aus Dreiecken, darüber die Knochen
		local root, wrist = P(s * 5, -3), P(s * 18, 12)
		local tips = { P(s * 34, 11), P(s * 33, 0), P(s * 26, -9), P(s * 16, -13) }
		for i = 1, 3 do
			k.tri(r, "UpReliefSkin", wrist, tips[i], tips[i + 1], 0, 0.9 + i * 0.06, if i % 2 == 0 then hex("#F3B93C") else hex("#E5A22B"))
		end
		k.tri(r, "UpReliefSkin", wrist, tips[4], root, 0, 0.85, hex("#F3B93C"))
		for i, t in tips do
			k.beam(r, "UpReliefBone", wrist + V3(0, 1, 0), t + V3(0, 1, 0), 1.3 + i * 0.02, GOLD)
		end
		k.beam(r, "UpReliefBone", root + V3(0, 1.2, 0), wrist + V3(0, 1.2, 0), 2.2, GOLD)
		k.part(r, "UpReliefClaw", CF(wrist + V3(0, 1.3, 0)) * ANG(0, rad(45), 0), V3(2.6, 1.6, 2.6), CREAM)
	end
	-- Kopf von vorn
	local function box(name: string, x: number, y: number, w: number, h: number, out: number, color: Color3, roll: number?, opts: any?)
		k.part(r, name, CF(x, out / 2, -y) * ANG(0, rad(roll or 0), 0), V3(w, out, h), color, opts)
	end
	box("UpReliefHead", 0, 1.5, 11, 9, 3, GOLD)
	box("UpReliefHead", 0, -5.5, 7.4, 7, 3.8, GOLD)
	box("UpReliefHead", 0, -8.2, 8.2, 3, 4.2, GOLDD)
	box("UpReliefCrest", 0, 6.4, 3.4, 3.4, 3.3, TEAL, 45)
	for _, s in { -1, 1 } do
		box("UpReliefEye", s * 3.3, 1.2, 2.9, 1.7, 3.5, GLOW, s * 16, NEON)
		box("UpReliefBrow", s * 3.4, 3, 4.8, 1.4, 3.9, GOLDD, s * 16)
		box("UpReliefNostril", s * 1.7, -7.6, 1.1, 1, 4.5, TEALD)
		box("UpReliefHorn", s * 5.2, 8, 2.4, 7, 2.6, CREAM, -s * 24)
		box("UpReliefHorn", s * 7.4, 12.2, 1.6, 4.4, 2.2, CREAM, s * 6)
		box("UpReliefFrill", s * 7.4, -0.6, 5, 2.2, 2, GOLDD, s * 12)
		box("UpReliefFrill", s * 6.6, -3.8, 4.2, 1.9, 1.8, GOLD, s * 34)
		box("UpReliefFang", s * 3, -10.4, 1.1, 2.4, 4, WHITE)
	end
end

local function mist(p: BasePart)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "UpMist"
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(WHITE)
	pe.Size = NumberSequence.new(3, 6)
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1.2, 2)
	pe.Speed = NumberRange.new(1, 2.5)
	pe.SpreadAngle = Vector2.new(40, 40)
	pe.Rate = 5
	pe.Parent = p
end

--- Wasserspeier mit Strahl: p an der Wandfläche, dir = Blickrichtung, s = Grösse, y1 = Wasseroberfläche.
local function spout(k: any, ctx: any, p: Vector3, dir: Vector3, s: number, y1: number, withMist: boolean)
	dragonHead(k, ctx, CFrame.lookAt(p, p + dir), s)
	local q = p + dir * (8.6 * s)
	local y0 = p.Y - 0.7 * s
	k.part(ctx, "UpSpoutFall", CFrame.lookAt(V3(q.X, (y0 + y1) / 2, q.Z), V3(q.X, (y0 + y1) / 2, q.Z) + dir), V3(2.6 * s, y0 - y1, 1 * s), WATER, { transparency = 0.2 })
	k.part(ctx, "UpSpoutFall", CFrame.lookAt(V3(q.X, (y0 + y1) / 2, q.Z) + dir * 0.35, V3(q.X, (y0 + y1) / 2, q.Z) + dir * 2), V3(1 * s, y0 - y1 - 0.2, 1 * s), WHITE, { transparency = 0.35 })
	local foam = k.disc(ctx, "UpSpoutFoam", q.X, q.Z, 5.6 * s, y1 - 0.1, y1 + 0.2, WHITE, { transparency = 0.15 })
	if withMist then
		mist(foam)
	end
end

local function arenaWater(k: any, ctx: any)
	for _, sx in { -1, 1 } do
		-- über den Becken an der Ost- und Westmauer
		for _, z in { 195, 253 } do
			spout(k, ctx, V3(sx * 200, -10, z), V3(-sx, 0, 0), 1.3, F + 1.5, true)
		end
		-- Becken-Rand: Goldleiste innen
		local x = sx * 172
		k.rect(ctx, "UpPoolTrim", x - 17.4, x + 17.4, CZ - 32.4, CZ - 31.6, F + 1.1, F + 1.7, GOLD)
		k.rect(ctx, "UpPoolTrim", x - 17.4, x + 17.4, CZ + 31.6, CZ + 32.4, F + 1.1, F + 1.7, GOLD)
		k.rect(ctx, "UpPoolTrim", x - 17.4, x - 16.6, CZ - 32.4, CZ + 32.4, F + 1.1, F + 1.75, GOLD)
		k.rect(ctx, "UpPoolTrim", x + 16.6, x + 17.4, CZ - 32.4, CZ + 32.4, F + 1.1, F + 1.75, GOLD)
		-- Strömung im Becken: von den Speiern zu den Abläufen an beiden Enden
		for _, e in { -1, 1 } do
			local pts = { { sx * 186, CZ + e * 29 }, { x, CZ + e * 25 }, { x, CZ + e * 32 } }
			for i = 1, 2 do
				local p, q = pts[i], pts[i + 1]
				k.M.Util.strip(ctx, "UpPoolFlow", p[1], p[2], q[1], q[2], 0, 4.4, F + 1.3, F + 1.56, aqua(0.5), 2, NEON)
				k.M.Util.strip(ctx, "UpPoolFlowCore", p[1], p[2], q[1], q[2], 0, 1.3, F + 1.3, F + 1.62, aqua(0.85), 0.6, NEON)
			end
			-- Überlauf am Beckenrand in die Bodenrinne
			k.rect(ctx, "UpPoolSpill", x - 1.4, x + 1.4, CZ + e * 33 - 1.6, CZ + e * 33 + 1.6, F + 1.2, F + 1.82, aqua(0.5), NEON)
			k.rect(ctx, "UpPoolSpill", x - 1.4, x + 1.4, CZ + e * 34.3 - 0.5, CZ + e * 34.3 + 0.5, F, F + 1.82, aqua(0.5), NEON)
			k.rect(ctx, "UpPoolSpillCore", x - 0.45, x + 0.45, CZ + e * 34.5 - 0.5, CZ + e * 34.5 + 0.5, F, F + 1.88, aqua(0.85), NEON)
		end
		-- kurzer Strahl aus den Speiern an der Pyramide in die Rinne
		k.part(ctx, "UpSpoutFall", CF(sx * 19.4, -10.3, 317.5), V3(2, 2.9, 0.8), WATER, { transparency = 0.2 })
		-- neben dem Relief
		local bx = sx * 50
		spout(k, ctx, V3(bx, -12, 69.2), V3(0, 0, 1), 1.1, F + 1.4, false)
		k.rect(ctx, "UpWallBasinWater", bx - 5.6, bx + 5.6, 71, 83.1, F, F + 1.4, WATER, { transparency = 0.1 })
		for _, b in { { bx - 7.3, bx - 5.5, 69.8, 84.8 }, { bx + 5.5, bx + 7.3, 69.8, 84.8 }, { bx - 5.5, bx + 5.5, 83, 84.8 } } do
			k.rect(ctx, "UpWallBasinRim", b[1], b[2], b[3], b[4], F, F + 2, CREAM, STONE_SOLID)
		end
	end
end

local function arenaFloor(k: any, ctx: any)
	local strip = k.M.Util.strip
	-- Sonnenhof: Achteck aus Lapis mit grosser Sonne, umrahmt von Gold und einer Lichtrinne
	local hx, hz, cut = 126, 68, 34
	local poly = k.toPoly({ { -hx + cut, CZ - hz }, { hx - cut, CZ - hz }, { hx, CZ - hz + cut }, { hx, CZ + hz - cut }, { hx - cut, CZ + hz }, { -hx + cut, CZ + hz }, { -hx, CZ + hz - cut }, { -hx, CZ - hz + cut } })
	k.fill(ctx, "UpCourt", poly, F - 0.3, F + 0.1, LAPIS, MATTE)
	-- Strahlen: je Viertel 18, 45 und 72 Grad, dazwischen kurze in Türkis
	for _, q in { { 18, 111, 5.2, 1 }, { 45, 101, 6.4, 1 }, { 72, 65.5, 5.2, 1 } } do
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local a = math.atan2(math.sin(rad(q[1])) * sz, math.cos(rad(q[1])) * sx)
				sunRay(k, ctx, "UpSunRayFloor", 0, CZ, a, 46.2, q[2], q[3], F - 0.2, F + 0.15, SUN, SUN2)
			end
		end
	end
	-- Rahmen: Goldband aussen, Lichtrinne in der Mitte, an den Wegen offen
	local n = #poly
	for i = 1, n do
		local p, q = poly[i], poly[i % n + 1]
		local parts = { { p, q } }
		if math.abs(p.Z - q.Z) < 0.1 and math.abs(p.X - q.X) > 100 then
			local s = math.sign(q.X - p.X)
			parts = { { p, V3(-13 * s, 0, p.Z) }, { V3(13 * s, 0, p.Z), q } }
		end
		for _, g in parts do
			strip(ctx, "UpMosaicEdge", g[1].X, g[1].Z, g[2].X, g[2].Z, 0, 7.4, F - 0.2, F + 0.12, MARBLE, 3, MATTE)
			channel(k, ctx, { { g[1].X, g[1].Z }, { g[2].X, g[2].Z } }, 2.2, F + 0.2, 0.45)
		end
	end
	-- Wasserläufe: aus den Becken, von den Wandbrunnen und vom Stufentempel zur Mitte
	local function at(deg: number, r: number, sx: number, sz: number): { number }
		return { math.cos(rad(deg)) * r * sx, CZ + math.sin(rad(deg)) * r * sz }
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			channel(k, ctx, { at(31, 46.5, sx, sz), at(31, 98, sx, sz), { sx * 172, CZ + sz * 50.5 }, { sx * 172, CZ + sz * 35 } }, 2.6, F + 0.2, 0.5)
		end
		channel(k, ctx, { at(59, 46.5, sx, -1), at(59, 97, sx, -1), { sx * 50, 85.5 } }, 2.6, F + 0.2, 0.5)
		channel(k, ctx, { at(59, 46.5, sx, 1), at(59, 71, sx, 1), { sx * 21, 298.6 } }, 2.6, F + 0.2, 0.5)
	end
	-- Mittelkreis: Sonne auf Lapis rund um die Klaue
	for i = 0, 23 do
		local a = (i + 0.5) / 24 * TAU
		local p = V3(math.cos(a), 0, math.sin(a))
		flatTri(k, ctx, "UpMidRay", V3(p.X * 34.5, 0, CZ + p.Z * 34.5), V3(p.X * 26, 0, CZ + p.Z * 26), V3(p.X * 34.5 - p.Z * 3.4, 0, CZ + p.Z * 34.5 + p.X * 3.4), F, F + 0.19, SUN, MATTE)
		flatTri(k, ctx, "UpMidRay", V3(p.X * 34.5, 0, CZ + p.Z * 34.5), V3(p.X * 26, 0, CZ + p.Z * 26), V3(p.X * 34.5 + p.Z * 3.4, 0, CZ + p.Z * 34.5 - p.X * 3.4), F, F + 0.19, SUN2, MATTE)
	end
	-- Pflaster ausserhalb: schmaler Achteck-Ring (an Wegen und Säulen offen) und Fugen von den Ecken zur Mauer
	for _, sx in { -1, 1 } do
		strip(ctx, "UpPaveLine", sx * 13, 124, sx * 108, 124, 0, 2.4, F - 0.2, F + 0.1, hex("#E3BE78"), 0, MATTE)
		strip(ctx, "UpPaveLine", sx * 108, 124, sx * 152, 168, 0, 2.4, F - 0.2, F + 0.1, hex("#E3BE78"), 1, MATTE)
		strip(ctx, "UpPaveLine", sx * 152, 280, sx * 108, 316, 0, 2.4, F - 0.2, F + 0.1, hex("#E3BE78"), 1, MATTE)
	end
	for _, sx in { -1, 1 } do
		for _, g in { { hx - cut, CZ - hz, 90, 80 }, { hx, CZ - hz + cut, 190, 143 }, { hx, CZ + hz - cut, 190, 326 }, { hx - cut, CZ + hz, 146, 371 } } do
			strip(ctx, "UpPaveLine", sx * g[1], g[2], sx * g[3], g[4], 0, 2.4, F - 0.2, F + 0.1, hex("#E3BE78"), 0, MATTE)
		end
	end
end

--- Sonne hinter der goldenen Statue, Kaskaden am Stufentempel.
local function templeUpgrade(k: any, ctx: any)
	-- Aufgehende Sonne hinter dem Drachen: Gold und Lapis, Strahlenkranz ragt über die Mauerkrone
	local c = CF(0, 25, 375)
	local function layer(d: number, front: number, color: Color3, opts: any?)
		return plate(k, ctx, "UpSun", c * CF(0, 0, front / 2), d, 4 - front, color, opts or MATTE)
	end
	local sun = layer(84, 0, SUN)
	layer(79.5, -0.3, LAPIS)
	-- Strahl aus zwei Keilen mit Grat: Winkel a, Radius r0 bis r1, halbe Breite w, Vorderkante z
	local function ray(a: number, r0: number, r1: number, w: number, z: number, light: Color3, dark: Color3)
		for _, s in { -1, 1 } do
			local rot = CFrame.fromMatrix(Vector3.zero, V3(0, 0, s), V3(0, s, 0), V3(-1, 0, 0))
			local cf = c * ANG(0, 0, a) * CF((r0 + r1) / 2, s * w / 2, z + 0.7)
			k.part(ctx, "UpSunRay", cf * rot, V3(1.4, w, r1 - r0), if s > 0 then light else dark, { shape = "Wedge", material = "Plaster" })
		end
	end
	for i = 0, 23 do
		local a = i / 24 * TAU
		if i % 2 == 0 then
			ray(a, 26, 38.6, 3.4, -2.7, SUN, SUN2)
		else
			ray(a, 26, 33.5, 2.9, -2.6, MARBLE, CREAM)
		end
	end
	for i = 0, 15 do
		ray((i + 0.5) / 16 * TAU, 41, if i % 2 == 0 then 50 else 46.5, 3.2, -1.2, SUN, SUN2)
	end
	layer(55, -1, SUN)
	layer(51.5, -1.3, aqua(0.45), NEON)
	layer(48.5, -1.6, SUN2)
	layer(46.5, -1.9, LAPIS)
	layer(30, -2.2, SUN)
	layer(27, -2.5, LAPIS2)
	for i = 0, 11 do
		k.part(ctx, "UpSunGem", c * ANG(0, 0, (i + 0.5) / 12 * TAU) * CF(19.2, 0, -3.1) * ANG(0, 0, rad(45)), V3(2.6, 2.6, 0.7), if i % 2 == 0 then aqua(0.6) else SUN, if i % 2 == 0 then NEON else MATTE)
	end
	k.light(sun, hex("#FFE08A"), 55, 1)
	for _, sx in { -1, 1 } do
		local x = sx * 19.4
		dragonHead(k, ctx, CF(x, F + 31.6, 324), 0.75)
		for i = 0, 3 do
			local zf = 341 - (33 - i * 4)
			local top = F + (i + 1) * 7
			local y0 = top - 7 + (if i > 0 then 0.3 else 0.2)
			k.rect(ctx, "UpCascade", x - 3.4, x + 3.4, zf - 1.7, zf - 0.7, y0, top + 0.3, aqua(0.46), NEON)
			k.rect(ctx, "UpCascadeCore", x - 1, x + 1, zf - 1.95, zf - 0.7, y0, top + 0.36, aqua(0.82), NEON)
			k.rect(ctx, "UpCascadeTread", x - 3.4, x + 3.4, zf - 0.7, zf + 3.9, top + 0.02, top + 0.35, aqua(0.46), NEON)
			k.rect(ctx, "UpCascadeTreadCore", x - 1, x + 1, zf - 0.7, zf + 3.9, top + 0.02, top + 0.41, aqua(0.82), NEON)
			for _, s in { -1, 1 } do
				k.rect(ctx, "UpCascadeCurb", x + s * 4 - 0.6, x + s * 4 + 0.6, zf - 1.5, zf + 3.9, top - 7, top + 0.8, IVORY, MATTE)
			end
		end
		k.rect(ctx, "UpTempleBasin", x - 5.2, x + 5.4, 299, 307.9, F, F + 0.2, GOLD, MATTE)
		k.rect(ctx, "UpTempleBasinWater", x - 4, x + 4.2, 300.2, 307.8, F, F + 0.28, aqua(0.4), NEON)
		-- Feuerschalen auf den Absätzen
		for i, b in { { 66, 1, 313 }, { 56, 2, 317 }, { 36, 4, 325 } } do
			fireBowl(k, ctx, sx * b[1], F + b[2] * 7, b[3], 3 - i * 0.3)
		end
		k.light(k.part(ctx, "UpFireLight", CF(sx * 62, F + 18, 310), V3(0.4, 0.4, 0.4), WHITE, { transparency = 1 }), hex("#FF9A48"), 36, 1.1)
		k.light(k.part(ctx, "UpWaterLight", CF(sx * 172, F + 6, CZ), V3(0.4, 0.4, 0.4), WHITE, { transparency = 1 }), GLOW, 34, 0.9)
	end
	-- Obelisken: zwei am Tempel, zwei an der Glaswand
	for _, sx in { -1, 1 } do
		obelisk(k, ctx, sx * 94, F, 322, 64)
		obelisk(k, ctx, sx * 76, F, 98, 52)
		-- Wasserfall vom Arena-Dach über die Inselkante
		edgeFall(k, ctx, V3(sx * 246.4, -0.4, 224), V3(sx, 0, 0), 22, 170)
	end
end

local function arenaColumns(k: any, ctx: any, env: any)
	-- Säulen: hohe mit Lapis-Band, zerbrochene tragen eine Feuerschale
	local boden = env.folder:FindFirstChild("Boden")
	if boden then
		for _, d in boden:GetChildren() do
			if d.Name == "ColumnCap" and d:IsA("BasePart") then
				local p = ctx.origin:PointToObjectSpace(d.Position)
				local top = p.Y + d.Size.Y / 2
				if top > F + 20 then
					k.disc(ctx, "UpColumnBand", p.X, p.Z, 5.7, F + 19, F + 21, TEAL, MATTE)
					k.disc(ctx, "UpColumnBand", p.X, p.Z, 5.9, F + 18.4, F + 19.2, GOLD, MATTE)
				else
					fireBowl(k, ctx, p.X, top, p.Z, 2.9)
				end
			end
		end
	end
	for _, sx in { -1, 1 } do
		-- Gebälk auf den zwei ganzen Säulen-Paaren
		for _, z in if sx < 0 then { 186, 264 } else { 160, 238 } do
			local x = sx * 138
			k.rect(ctx, "UpArchitrave", x - 3, x + 3, z - 4.6, z + 30.6, F + 26, F + 29.6, IVORY, MATTE)
			k.rect(ctx, "UpArchitraveBand", x - 3.2, x + 3.2, z - 4.8, z + 30.8, F + 27.2, F + 28.4, TEAL, MATTE)
			k.rect(ctx, "UpArchitraveTrim", x - 3.8, x + 3.8, z - 5.4, z + 31.4, F + 29.6, F + 30.8, GOLD, MATTE)
			for i = 0, 2 do
				bush(k, ctx, env.rng, x, F + 30.6, z + 3 + i * 10, if i == 1 then 5.4 else 4, 4)
			end
			for i = 0, 5 do
				local L = 4 + (i * 5) % 7
				strand(k, ctx, V3(x - sx * 3.8, F + 31.1, z - 1 + i * 5.6), V3(-sx, 0, 0), 2.4, L, i, i % 2 == 0)
			end
		end
	end
	-- Ranken an den Horsten
	for _, p in { { -152, 300, 34 }, { 152, 300, 46 }, { -150, 140, 30 }, { 150, 140, 42 } } do
		for i = 1, 3 do
			local a = math.atan2(CZ - p[2], -p[1]) + rad(-64 + i * 32)
			local out = V3(math.cos(a), 0, math.sin(a))
			strand(k, ctx, V3(p[1], F + p[3] - 0.1, p[2]) + out * 13, out, 2.8, 5 + (i * 5) % 8, i, true)
		end
	end
end

--- Bestehende Teile: Farbe und mattes Material (absolute Werte, mehrfach aufrufbar).
local function refloor(folder: Instance, sub: string, map: { [string]: { any } })
	local f = folder:FindFirstChild(sub)
	if f == nil then
		return
	end
	for _, d in f:GetDescendants() do
		local m = map[d.Name]
		if m and d:IsA("BasePart") then
			d.Color = m[1]
			if m[2] then
				d.Material = m[2]
			end
		end
	end
end

function World.arena(k: any, ctx: any, env: any)
	recolor(env.folder, "Walls", {
		WallPanel = WALL, WallPillar = IVORY, WallPlinth = hex("#B88E52"), WallCap = IVORY, WallJoint = WALL_JOINT,
		GlassBase = WALL, Buttress = hex("#D9B678"), GateLintel = GOLD, Banner = BANNER, BannerTip = BANNER, BannerMark = LAPIS2, BannerHem = LAPIS, BannerTrim = IVORY,
	})
	-- Boden matt: Sand, Fels und glatter Kunststoff spiegeln die tiefe Sonne als weissen Fleck, Plaster nicht.
	local P = Enum.Material.Plaster
	local FLOOR = hex("#FFEFC8")
	refloor(env.folder, "Boden", {
		ArenaFloor = { FLOOR, P }, ArenaFloorBlob = { FLOOR, P }, ArenaFloorEdge = { LAPIS, P }, ArenaPebble = { MARBLE, P },
		PathSlab = { MARBLE, P }, MidDisc = { LAPIS, P }, FighterPad = { LAPIS2, P }, MidRing = { SUN, P }, FighterRing = { SUN, P },
		ColumnShaft = { IVORY, P }, ColumnCap = { GOLD, P }, ColumnBase = { SAND, P }, PoolRim = { IVORY, P }, PoolWater = { hex("#2BC4CC"), P },
		TempleStep = { MARBLE, P }, PerchTrim = { GOLD }, PerchRock = { hex("#E0BC84") }, TempleStairSide = { MARBLE, P }, StatuePlinth = { IVORY, P }, RuinDrum = { SAND, P },
	})
	local boden = env.folder:FindFirstChild("Boden")
	if boden then
		for _, d in boden:GetDescendants() do
			if d.Name == "TempleTier" or d.Name == "TempleTrim" then
				local p = d :: BasePart
				local even = math.floor((ctx.origin:PointToObjectSpace(p.Position).Y - F) / 7) % 2 == 0
				p.Material = P
				p.Color = if d.Name == "TempleTier" then (if even then MARBLE else hex("#F7E2B4")) else (if even then GOLD else TEAL)
			end
		end
	end
	arenaWalls(k, ctx, env)
	relief(k, ctx)
	arenaWater(k, ctx)
	arenaFloor(k, ctx)
	templeUpgrade(k, ctx)
	arenaColumns(k, ctx, env)
	motes(k.part(ctx, "UpMoteField", CF(0, F + 2, 230), V3(250, 0.2, 180), WHITE, { transparency = 1 }), 8)
end

-- Blender-Modelle (ServerStorage.MapModels.Hero), gesetzt von Upscale.Hero.
local function spout(x: number, y: number, z: number, yaw: number, scale: number)
	return { model = "TempelSpeier", cf = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0), scale = scale, replace = { "UpHead" }, radius = 14 }
end
World.heroes = {
	arena = {
		{ model = "TempelDrache", cf = CFrame.new(0, 2, 341), scale = 1, replace = { "Statue" }, radius = 40 },
		spout(-200, -10, 195, -90, 1.3), spout(-200, -10, 253, -90, 1.3),
		spout(200, -10, 195, 90, 1.3), spout(200, -10, 253, 90, 1.3),
		spout(-50, -12, 69.2, 180, 1.1), spout(50, -12, 69.2, 180, 1.1),
		spout(-19.4, -8.4, 324, 0, 0.75), spout(19.4, -8.4, 324, 0, 0.75),
	},
}

return World
