--!strict
--[[
	SeaWorldBuilder/Teile – gemeinsame Helfer der Unterwasserwelt: Modelle aus ServerStorage.MapModels.See setzen, Ringe,
	Muschel-Mosaike, Luftblasen, Blasen-Säulen, Lichtstrahlen, Muschel-Türme, Bepflanzung, Materialien.
]]

local ServerStorage = game:GetService("ServerStorage")

local T = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)

T.NEON = { material = "Neon" }
T.SOLID = { collide = true }

function T.template(name: string): Instance?
	local models = ServerStorage:FindFirstChild("MapModels")
	local lib = models and models:FindFirstChild("See")
	return lib and lib:FindFirstChild(name)
end

--[[
	Setzt ein Modell (Nullpunkt = Fuss, Blick nach lokal -Z). opts:
	  color   Farbe des Hauptteils (malt über die Eckenfarben)    colors  { [Teil-Name] = Farbe }
	  collide, shadow, group (true = immer in ein Model packen), attr (Attribute am Model)
	Rückgabe: Model oder einzelnes Teil, nil wenn die Vorlage fehlt.
]]
function T.model(ctx: any, name: string, cf: CFrame, scale: number, opts: any?): Instance?
	local o = opts or {}
	local tpl = T.template(name)
	if tpl == nil then
		warn(`[SeaWorld] Modell {name} fehlt in ServerStorage.MapModels.See`)
		return nil
	end
	local kids = tpl:GetChildren()
	local holder: Instance = ctx.parent
	local model: Model? = nil
	if #kids > 1 or o.group then
		local m = Instance.new("Model")
		m.Name = name
		model = m
		holder = m
	end
	local world = ctx.origin * cf
	local turned = world * ANG(0, math.pi, 0) -- die Vorlagen schauen nach +Z
	local last: BasePart? = nil
	for _, src in kids do
		if src:IsA("BasePart") then
			local p = src:Clone()
			local rel = src.CFrame
			p.Size = src.Size * scale
			p.CFrame = turned * (CF(rel.Position * scale) * rel.Rotation)
			local c = (o.colors and o.colors[src.Name]) or (src.Name == "Teil" and o.color) or nil
			if c then
				p.Color = c
			end
			if o.collide then
				p.CanCollide = true
				p.CanQuery = true
			end
			p.CastShadow = o.shadow == true and not (string.sub(src.Name, 1, 4) == "glow")
			if model == nil then
				p.Name = name
			end
			p.Parent = holder
			ctx.counter.n += 1
			last = p
		end
	end
	if model then
		model.WorldPivot = world
		for key, v in o.attr or {} do
			model:SetAttribute(key, v)
		end
		model.Parent = ctx.parent
		return model
	end
	return last
end

--- Ring aus Balken in der Bodenebene, optional nur von Winkel a0 bis a1.
function T.ring(k: any, ctx: any, name: string, x: number, z: number, r: number, width: number, y0: number, y1: number, n: number, color: Color3, opts: any?, a0: number?, a1: number?)
	local from, to = a0 or 0, a1 or TAU
	local da = (to - from) / n
	local seg = 2 * (r + width / 2) * math.tan(da / 2) + 0.05
	for i = 1, n do
		local a = from + (i - 0.5) * da
		k.part(ctx, name, CF(x + math.cos(a) * r, (y0 + y1) / 2, z + math.sin(a) * r) * ANG(0, -a, 0), V3(width, y1 - y0, seg), color, opts)
	end
end

--- Muschel-Mosaik am Boden: Fächer aus Rippen, Spitze bei (x, z), öffnet in Richtung dir (Bogenmass, 0 = +X, +90° = +Z).
function T.fan(k: any, ctx: any, x: number, z: number, y: number, r: number, dir: number, c1: Color3, c2: Color3, c3: Color3, spread: number?, ribs: number?, h: number?)
	local n = ribs or 5
	local s = spread or 1.9
	local t = h or 0.12
	local da = s / n
	for i = 1, n do
		local a = dir - s / 2 + (i - 0.5) * da
		local far = r * (0.86 + 0.14 * math.cos((a - dir) * 0.9))
		local p0 = V3(x + math.cos(a) * r * 0.12, 0, z + math.sin(a) * r * 0.12)
		local p1 = V3(x + math.cos(a - da * 0.47) * far, 0, z + math.sin(a - da * 0.47) * far)
		local p2 = V3(x + math.cos(a + da * 0.47) * far, 0, z + math.sin(a + da * 0.47) * far)
		k.tri(ctx, "MosaikMuschel", p0, p1, p2, y - 0.3, y + t, if i % 2 == 0 then c1 else c2)
		k.disc(ctx, "MosaikMuschelRand", (p1.X + p2.X) / 2, (p1.Z + p2.Z) / 2, far * da * 0.9, y - 0.3, y + t - 0.03, if i % 2 == 0 then c1 else c2)
	end
	k.disc(ctx, "MosaikPerle", x, z, r * 0.3, y - 0.3, y + t + 0.05, c3)
end

--- Kugel-Netz (Ellipsoid), auch von innen sichtbar mit inside = true.
function T.ellipsoid(k: any, ctx: any, name: string, cf: CFrame, size: Vector3, color: Color3, opts: any?, inside: boolean?): BasePart
	local biggest = math.max(size.X, size.Y, size.Z)
	local base = math.min(biggest, 2000)
	local p = k.part(ctx, name, cf, V3(base, base, base), color, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = (size / base) * (if inside then -1 else 1)
	mesh.Parent = p
	return p
end

--- Luftblase: dünne Hülle (aussen und innen), helle Glanz-Bögen, Schaum-Kranz am Boden (footY = nil: keiner).
function T.bubble(k: any, ctx: any, c: Vector3, size: Vector3, color: Color3, arcs: number)
	T.ellipsoid(k, ctx, "Luftblase", CF(c), size, color, { transparency = 0.9 })
	T.ellipsoid(k, ctx, "LuftblaseInnen", CF(c), size * 0.995, color, { transparency = 0.9 }, true)
	local rx, ry, rz = size.X / 2, size.Y / 2, size.Z / 2
	local function at(az: number, el: number): Vector3
		return c + V3(math.cos(el) * math.cos(az) * rx, math.sin(el) * ry, math.cos(el) * math.sin(az) * rz) * 1.002
	end
	for i = 1, arcs do
		local az = i / arcs * TAU + 0.6
		local n = 12
		for j = 1, n do
			local e0, e1 = 0.62 + (j - 1) * 0.044, 0.62 + j * 0.044 + 0.004
			local p, q = at(az + j * 0.03, e0), at(az + (j + 1) * 0.03, e1)
			local out = ((p + q) / 2 - c).Unit
			local w = size.X * 0.008 * math.sin(j / (n + 1) * math.pi) + size.X * 0.001
			k.part(ctx, "BlasenGlanz", CFrame.lookAt((p + q) / 2, q, out), V3(w, size.X * 0.0016, (q - p).Magnitude), WHITE, { material = "Neon", transparency = 0.8 })
		end
		local d = at(az - 0.12, 0.86)
		k.part(ctx, "BlasenGlanz", CF(d), V3(1, 1, 1) * size.X * 0.01, WHITE, { material = "Neon", transparency = 0.5, shape = "Ball" })
	end
end

local bubbleTexture: string? = nil
local function texture(): string
	if bubbleTexture == nil then
		bubbleTexture = "rbxasset://textures/particles/sparkles_main.dds"
		local world = workspace:FindFirstChild("Drachenwelt")
		for _, d in if world then world:GetDescendants() else {} do
			if d:IsA("ParticleEmitter") and d.Name == "fuserBubbles" and d.Texture ~= "" then
				bubbleTexture = d.Texture
				break
			end
		end
	end
	return bubbleTexture :: string
end

--- Aufsteigende Blasen über einer Fläche.
function T.bubbles(k: any, ctx: any, x: number, y: number, z: number, w: number, height: number, rate: number, size: number)
	local p = k.part(ctx, "BlasenQuelle", CF(x, y, z), V3(w, 1, w), WHITE, { transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Blasen"
	e.Texture = texture()
	e.Color = ColorSequence.new(WHITE)
	e.LightEmission = 0.5
	e.EmissionDirection = Enum.NormalId.Top
	local speed = 14
	e.Speed = NumberRange.new(speed * 0.8, speed * 1.2)
	e.Lifetime = NumberRange.new(height / speed * 0.8, height / speed)
	e.Rate = rate
	e.SpreadAngle = Vector2.new(5, 5)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, size * 1.3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = p
	return p
end

--- Lichtstrahl von oben (Beam, zeigt immer zur Kamera).
function T.ray(k: any, ctx: any, top: Vector3, bottom: Vector3, w0: number, w1: number, color: Color3, transparency: number)
	local p = k.part(ctx, "Lichtstrahl", CF(top), V3(1, 1, 1), color, { transparency = 1 })
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a1.Position = bottom - top
	a0.Parent, a1.Parent = p, p
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = true
	b.Width0, b.Width1 = w0, w1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Segments = 1
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transparency), NumberSequenceKeypoint.new(0.6, 1 - (1 - transparency) * 0.6), NumberSequenceKeypoint.new(1, 1) })
	b.Parent = p
end

--- Rundturm mit Goldringen, Leucht-Fenstern, Muschel-Reliefs und Schneckenhaus-Dach.
function T.tower(k: any, ctx: any, th: any, x: number, y: number, z: number, d: number, h: number)
	k.disc(ctx, "TurmFuss", x, z, d * 1.35, y, y + h * 0.08, k.tone(th.stone, -0.12), T.SOLID)
	k.disc(ctx, "TurmSchaft", x, z, d, y + h * 0.08, y + h, th.stone, T.SOLID)
	for _, f in { 0.12, 0.52, 0.97 } do
		k.disc(ctx, "TurmRing", x, z, d * 1.12, y + h * f, y + h * f + h * 0.035, th.gold)
	end
	k.disc(ctx, "TurmKranz", x, z, d * 1.3, y + h, y + h * 1.06, k.tone(th.stone, 0.15), T.SOLID)
	for i = 1, 6 do
		local a = i / 6 * TAU
		local out = V3(math.cos(a), 0, math.sin(a))
		local at = CFrame.lookAt(V3(x, y + h * 0.74, z) + out * d * 0.5, V3(x, y + h * 0.74, z) + out * d)
		k.part(ctx, "TurmFenster", at, V3(d * 0.17, h * 0.2, 0.7), th.lamp, T.NEON)
		k.part(ctx, "TurmFensterRahmen", at * CF(0, -h * 0.115, -0.2), V3(d * 0.27, h * 0.03, 1.2), th.gold)
		T.model(ctx, "Seestern", CFrame.lookAt(V3(x, y + h * 0.33, z) + out * d * 0.5, V3(x, y + h * 0.33, z) + out * d) * ANG(-math.pi / 2, 0, 0), d * 0.075, { color = th.coral[i % #th.coral + 1] })
	end
	T.model(ctx, "Schneckendach", CF(x, y + h * 1.06 + d * 0.12, z) * ANG(0, x, 0), d * 0.095, { color = th.canopy[1]:Lerp(WHITE, 0.15), shadow = true })
end

--- Pflanze aus th.plants würfeln und setzen.
function T.plant(k: any, ctx: any, th: any, rng: any, x: number, y: number, z: number, size: number?)
	local total = 0
	for _, p in th.plants do
		total += p[2]
	end
	local r = k.range(rng, 0, total)
	for _, p in th.plants do
		r -= p[2]
		if r <= 0 then
			local c = th.coral[k.M.Util.int(rng, 1, #th.coral)]
			local natural = string.sub(p[1], 1, 6) == "Schlot" or string.sub(p[1], 1, 7) == "Eisnade" or string.sub(p[1], 1, 7) == "Leuchtp" or string.sub(p[1], 1, 6) == "Roehre"
			T.model(ctx, p[1], CF(x, y, z) * ANG(k.range(rng, -0.08, 0.08), k.range(rng, 0, TAU), k.range(rng, -0.08, 0.08)), k.range(rng, p[3], p[4]) * (size or 1), { color = if natural then nil else c })
			return
		end
	end
end

function T.rock(k: any, ctx: any, th: any, rng: any, x: number, y: number, z: number, size: number, solid: boolean?)
	local c = th.tint:Lerp(WHITE, k.range(rng, 0.3, 0.75))
	T.model(ctx, `Fels{k.M.Util.int(rng, 1, 3)}`, CF(x, y, z) * ANG(k.range(rng, -0.14, 0.14), k.range(rng, 0, TAU), k.range(rng, -0.14, 0.14)), size, { color = c, collide = solid, shadow = size > 1.4 })
end

local MATERIALS: { [string]: string } = {
	Meeresboden = "Sand", Duene = "Sand", TerrasseSand = "Sand", ArenaFloor = "Sand", ArenaFloorBlob = "Sand", ArenaFloorEdge = "Sand", InselSand = "Sand", RingDeck = "Sand",
	TerrasseFels = "Rock", InselFels = "Rock", RingBody = "Rock", RingRock = "Rock", RingDirt = "Rock", RingSpike = "Rock",
}
--- Materialien nach Teil-Namen (nur glatte Teile).
function T.materials(root: Instance, setId: string)
	local i = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.SmoothPlastic then
			local m = MATERIALS[d.Name]
			if m then
				if m == "Rock" and setId == "Vulkan" then
					m = "Basalt"
				end
				d.Material = (Enum.Material :: any)[m]
			end
		end
		i += 1
		if i % 4000 == 0 then
			task.wait()
		end
	end
end

return T
